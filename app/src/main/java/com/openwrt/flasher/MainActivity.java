package com.openwrt.flasher;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.net.ConnectivityManager;
import android.net.LinkAddress;
import android.net.LinkProperties;
import android.net.Network;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.DatagramSocket;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InterfaceAddress;
import java.net.NetworkInterface;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.regex.Pattern;

public class MainActivity extends Activity {

    private static final int PICK_FILE = 1;
    private static final int MAX_SIZE = 64 * 1024 * 1024;
    private static final Pattern IPV4 = Pattern.compile(
            "((25[0-5]|2[0-4]\\d|1?\\d?\\d)\\.){3}(25[0-5]|2[0-4]\\d|1?\\d?\\d)");

    private EditText ipField;
    private TextView statusView;
    private Button pickButton;
    private Button uploadButton;
    private TextView fileInfo;
    private TextView logView;
    private ProgressBar progressBar;

    private byte[] firmware;
    private String firmwareName;
    private volatile boolean busy;
    private Thread scanner;
    private String announced;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.activity_main);
        ipField = (EditText) findViewById(R.id.ip);
        statusView = (TextView) findViewById(R.id.status);
        pickButton = (Button) findViewById(R.id.pick);
        uploadButton = (Button) findViewById(R.id.upload);
        fileInfo = (TextView) findViewById(R.id.fileInfo);
        logView = (TextView) findViewById(R.id.log);
        progressBar = (ProgressBar) findViewById(R.id.progress);

        pickButton.setOnClickListener(v -> pickFile());
        uploadButton.setOnClickListener(v -> confirmUpload());
    }

    @Override
    protected void onResume() {
        super.onResume();
        scanner = new Thread(this::scanLoop);
        scanner.start();
    }

    @Override
    protected void onPause() {
        scanner.interrupt();
        scanner = null;
        super.onPause();
    }

    @Override
    public void onBackPressed() {
        if (busy) {
            Toast.makeText(this, "انتظر حتى تنتهي العملية", Toast.LENGTH_SHORT).show();
        } else {
            super.onBackPressed();
        }
    }

    private void pickFile() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        startActivityForResult(intent, PICK_FILE);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent result) {
        if (requestCode != PICK_FILE || resultCode != RESULT_OK || result == null) {
            return;
        }
        Uri uri = result.getData();
        firmware = null;
        setBusy(true);
        fileInfo.setText("جاري قراءة الملف...");
        new Thread(() -> {
            try {
                String name = displayName(uri);
                byte[] data = read(uri);
                String hash = sha256(data);
                runOnUiThread(() -> {
                    firmware = data;
                    firmwareName = name;
                    fileInfo.setText(name + "\nالحجم: " + data.length + " بايت\nSHA-256: " + hash);
                    setBusy(false);
                });
            } catch (Exception e) {
                runOnUiThread(() -> {
                    fileInfo.setText("تعذرت قراءة الملف: " + e.getMessage());
                    setBusy(false);
                });
            }
        }).start();
    }

    private String displayName(Uri uri) {
        String name = null;
        try (Cursor cursor = getContentResolver().query(uri, null, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                int column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (column >= 0) {
                    name = cursor.getString(column);
                }
            }
        }
        return name != null ? name : "firmware.bin";
    }

    private byte[] read(Uri uri) throws IOException {
        try (InputStream in = getContentResolver().openInputStream(uri)) {
            if (in == null) {
                throw new IOException("لا يمكن فتح الملف");
            }
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[65536];
            int count;
            while ((count = in.read(buffer)) != -1) {
                out.write(buffer, 0, count);
                if (out.size() > MAX_SIZE) {
                    throw new IOException("الملف أكبر من 64MB");
                }
            }
            if (out.size() == 0) {
                throw new IOException("الملف فارغ");
            }
            return out.toByteArray();
        }
    }

    private static String sha256(byte[] data) throws Exception {
        StringBuilder hex = new StringBuilder();
        for (byte b : MessageDigest.getInstance("SHA-256").digest(data)) {
            hex.append(String.format("%02x", b & 0xFF));
        }
        return hex.toString();
    }

    private String deviceIp() {
        String ip = ipField.getText().toString().trim();
        if (!IPV4.matcher(ip).matches()) {
            ipField.setError("عنوان غير صحيح");
            return null;
        }
        return ip;
    }

    /**
     * Creates a socket that goes out through the network the device is on. Without this,
     * Android may send packets over mobile data because the local link has no internet.
     */
    private DatagramSocket openSocket(InetAddress device) throws IOException {
        ConnectivityManager manager =
                (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
        for (Network network : manager.getAllNetworks()) {
            LinkProperties properties = manager.getLinkProperties(network);
            if (properties == null) {
                continue;
            }
            for (LinkAddress address : properties.getLinkAddresses()) {
                if (sameSubnet(address.getAddress(), device, address.getPrefixLength())) {
                    DatagramSocket socket = new DatagramSocket();
                    try {
                        network.bindSocket(socket);
                    } catch (IOException e) {
                        socket.close();
                        throw e;
                    }
                    return socket;
                }
            }
        }
        // Interfaces that Android does not list as networks (hotspot, some USB adapters).
        for (NetworkInterface nic : Collections.list(NetworkInterface.getNetworkInterfaces())) {
            for (InterfaceAddress address : nic.getInterfaceAddresses()) {
                if (sameSubnet(address.getAddress(), device, address.getNetworkPrefixLength())) {
                    return new DatagramSocket();
                }
            }
        }
        throw new IOException("الهاتف ليس في نفس شبكة الجهاز. اضبط IP ثابت مثل 192.168.1.254");
    }

    private static boolean sameSubnet(InetAddress local, InetAddress remote, int prefix) {
        if (!(local instanceof Inet4Address) || prefix <= 0 || prefix > 32) {
            return false;
        }
        byte[] a = local.getAddress();
        byte[] b = remote.getAddress();
        for (int bit = 0; bit < prefix; bit++) {
            int mask = 0x80 >> (bit % 8);
            if ((a[bit / 8] & mask) != (b[bit / 8] & mask)) {
                return false;
            }
        }
        return true;
    }

    /** Looks for devices every few seconds while the app is on screen. */
    private void scanLoop() {
        while (!Thread.currentThread().isInterrupted()) {
            if (!busy) {
                Discovery.Device best = null;
                String error = null;
                try {
                    for (Discovery.Device device : scanAll()) {
                        if (best == null || (device.recovery && !best.recovery)) {
                            best = device;
                        }
                    }
                } catch (Exception e) {
                    error = e.getMessage();
                }
                Discovery.Device found = best;
                String problem = error;
                runOnUiThread(() -> showStatus(found, problem));
            }
            try {
                Thread.sleep(2000);
            } catch (InterruptedException e) {
                return;
            }
        }
    }

    /** Broadcasts on every local IPv4 network the phone is connected to. */
    private List<Discovery.Device> scanAll() throws IOException {
        List<Discovery.Device> found = new ArrayList<>();
        for (NetworkInterface nic : Collections.list(NetworkInterface.getNetworkInterfaces())) {
            if (!nic.isUp() || nic.isLoopback()) {
                continue;
            }
            for (InterfaceAddress address : nic.getInterfaceAddresses()) {
                InetAddress broadcast = address.getBroadcast();
                if (!(address.getAddress() instanceof Inet4Address) || broadcast == null) {
                    continue;
                }
                List<InetAddress> targets = new ArrayList<>();
                targets.add(broadcast);
                targets.add(InetAddress.getByName("255.255.255.255"));
                // The usual recovery address, in case broadcasts are filtered.
                targets.add(InetAddress.getByName("192.168.1.20"));
                try (DatagramSocket socket = openSocket(address.getAddress())) {
                    found.addAll(Discovery.scan(socket, targets, 1200));
                } catch (IOException ignored) {
                    // this interface cannot be used; try the next one
                }
            }
        }
        return found;
    }

    private void showStatus(Discovery.Device device, String error) {
        if (busy) {
            return;
        }
        if (device == null) {
            announced = null;
            statusView.setBackgroundColor(0xFFE0E0E0);
            statusView.setText(error != null ? "تعذر البحث: " + error
                    : "جاري البحث عن جهاز...\nتأكد من التوصيل ومن IP الهاتف");
            return;
        }
        String ip = device.address.getHostAddress();
        statusView.setBackgroundColor(device.recovery ? 0xFFC8E6C9 : 0xFFBBDEFB);
        statusView.setText((device.recovery
                ? "✔ جهاز في وضع الاستعادة"
                : "تم العثور على جهاز (ليس في وضع الاستعادة حسب رده)")
                + "\n" + ip + "\n" + device.description);
        String key = ip + device.recovery;
        if (!key.equals(announced)) {
            announced = key;
            ipField.setText(ip);
            if (device.recovery) {
                statusView.performHapticFeedback(android.view.HapticFeedbackConstants.LONG_PRESS);
                Toast.makeText(this, "تم العثور على جهاز في وضع الاستعادة",
                        Toast.LENGTH_LONG).show();
            }
        }
    }

    private void confirmUpload() {
        String ip = deviceIp();
        if (ip == null || firmware == null) {
            return;
        }
        StringBuilder message = new StringBuilder();
        String lower = firmwareName.toLowerCase(java.util.Locale.ROOT);
        if (lower.contains("sysupgrade")) {
            message.append("⚠ هذا ملف sysupgrade، وهو غير مخصص للتثبيت عبر وضع الاستعادة. "
                    + "استخدم ملف factory.\n\n");
        } else if (!hasUbiquitiHeader(firmware)) {
            message.append("⚠ الملف لا يبدأ بترويسة فيرموير Ubiquiti المعتادة (UBNT / OPEN). "
                    + "تأكد أنه الملف الصحيح لجهازك.\n\n");
        }
        message.append("سيتم رفع ").append(firmwareName).append(" إلى ").append(ip)
                .append("\nملف لطراز خاطئ قد يعطل الجهاز. لا تفصل الكهرباء أثناء العملية.");
        new AlertDialog.Builder(this)
                .setTitle("تأكيد الرفع")
                .setMessage(message)
                .setPositiveButton("ارفع", (dialog, which) -> upload(ip))
                .setNegativeButton("إلغاء", null)
                .show();
    }

    private static boolean hasUbiquitiHeader(byte[] data) {
        if (data.length < 4) {
            return false;
        }
        String magic = new String(data, 0, 4, java.nio.charset.StandardCharsets.US_ASCII);
        return magic.equals("UBNT") || magic.equals("OPEN");
    }

    private void upload(String ip) {
        byte[] data = firmware;
        // TFTP file names are ASCII; recovery loaders do not care about the exact name.
        String name = firmwareName.replaceAll("[^A-Za-z0-9._-]", "_");
        setBusy(true);
        progressBar.setProgress(0);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        log("بدء الرفع إلى " + ip + " ...");
        new Thread(() -> {
            String message;
            try {
                InetAddress device = InetAddress.getByName(ip);
                try (DatagramSocket socket = openSocket(device)) {
                    int[] shown = {-1};
                    new TftpClient(socket, device).upload(name, data, (sent, total) -> {
                        int permille = (int) (sent * 1000L / total);
                        if (permille != shown[0]) {
                            shown[0] = permille;
                            runOnUiThread(() -> progressBar.setProgress(permille));
                        }
                    });
                }
                message = "✔ تم إرسال الملف. الجهاز الآن يتحقق منه ويكتبه.\n"
                        + "لا تفصل الكهرباء لمدة 5 إلى 10 دقائق. بعدها اضبط IP الهاتف على "
                        + "192.168.1.10 وافتح 192.168.1.1\n"
                        + "إن بقي الجهاز على فيرمويره القديم فقد رفض الملف.";
            } catch (Exception e) {
                message = "✖ فشل الرفع: " + e.getMessage();
            }
            String text = message;
            runOnUiThread(() -> {
                log(text);
                getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                setBusy(false);
            });
        }).start();
    }

    private void setBusy(boolean value) {
        busy = value;
        ipField.setEnabled(!value);
        pickButton.setEnabled(!value);
        uploadButton.setEnabled(!value && firmware != null);
    }

    private void log(String text) {
        logView.append(text + "\n");
        View parent = (View) logView.getParent().getParent();
        parent.post(() -> ((android.widget.ScrollView) parent).fullScroll(View.FOCUS_DOWN));
    }
}
