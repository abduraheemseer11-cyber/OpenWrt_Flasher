package com.openwrt.flasher;

import java.io.IOException;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetAddress;
import java.net.SocketTimeoutException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Ubiquiti discovery protocol (UDP 10001). */
public final class Discovery {

    private static final int PORT = 10001;

    /** One device that answered a discovery request. */
    public static final class Device {
        public final InetAddress address;
        public final String description;
        public final boolean recovery;

        Device(InetAddress address, String description, boolean recovery) {
            this.address = address;
            this.description = description;
            this.recovery = recovery;
        }
    }

    private Discovery() {
    }

    /** Sends a request to every target and collects the answers that arrive in time. */
    public static List<Device> scan(DatagramSocket socket, List<InetAddress> targets,
                                    int waitMillis) throws IOException {
        return scan(socket, targets, waitMillis, PORT);
    }

    static List<Device> scan(DatagramSocket socket, List<InetAddress> targets,
                             int waitMillis, int port) throws IOException {
        byte[][] requests = {{1, 0, 0, 0}, {2, 8, 0, 0}};
        socket.setBroadcast(true);
        for (InetAddress target : targets) {
            for (byte[] request : requests) {
                try {
                    socket.send(new DatagramPacket(request, request.length, target, port));
                } catch (IOException ignored) {
                    // some networks refuse broadcast; the other targets still work
                }
            }
        }
        Map<InetAddress, Device> found = new LinkedHashMap<>();
        byte[] buffer = new byte[2048];
        long deadline = System.nanoTime() + waitMillis * 1_000_000L;
        while (true) {
            long left = (deadline - System.nanoTime()) / 1_000_000L;
            if (left <= 0) {
                break;
            }
            socket.setSoTimeout((int) left);
            DatagramPacket in = new DatagramPacket(buffer, buffer.length);
            try {
                socket.receive(in);
            } catch (SocketTimeoutException e) {
                break;
            }
            if (in.getLength() <= 4) {
                continue; // our own request echoed back
            }
            Device device = parse(in.getAddress(), buffer, in.getLength());
            Device known = found.get(device.address);
            if (known == null || (device.recovery && !known.recovery)) {
                found.put(device.address, device);
            }
        }
        return new ArrayList<>(found.values());
    }

    /** Response: 4-byte header, then fields of type(1), length(2), value. */
    static Device parse(InetAddress address, byte[] data, int size) {
        int version = data[0];
        int flagsType = version == 2 ? 0x17 : 0x18;
        boolean recovery = false;
        StringBuilder text = new StringBuilder();
        int pos = 4;
        while (pos + 3 <= size) {
            int type = data[pos] & 0xFF;
            int length = ((data[pos + 1] & 0xFF) << 8) | (data[pos + 2] & 0xFF);
            pos += 3;
            if (pos + length > size) {
                break;
            }
            String label = null;
            if (type == 0x03) {
                label = "الإصدار";
            } else if (type == 0x0B) {
                label = "الاسم";
            } else if (type == 0x0C || (type == 0x15 && version == 2)) {
                label = "الطراز";
            }
            if (label != null) {
                text.append(label).append(": ")
                        .append(new String(data, pos, length, StandardCharsets.UTF_8))
                        .append('\n');
            }
            if (type == flagsType && length > 0 && (data[pos + length - 1] & 8) != 0) {
                recovery = true;
            }
            pos += length;
        }
        return new Device(address, text.toString().trim(), recovery);
    }
}
