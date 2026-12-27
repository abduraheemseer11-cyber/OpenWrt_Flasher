package com.openwrt.flasher;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetAddress;
import java.net.SocketTimeoutException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

/** TFTP upload (write request) with optional blksize negotiation: RFC 1350 / 2347 / 2348. */
public final class TftpClient {

    public interface Listener {
        void onProgress(int sentBytes, int totalBytes);
    }

    /** The device answered with a TFTP ERROR packet. */
    public static final class ServerException extends IOException {
        public final int code;

        ServerException(int code, String message) {
            super("الجهاز رفض العملية (" + code + "): " + message);
            this.code = code;
        }
    }

    private static final int OP_WRQ = 2;
    private static final int OP_DATA = 3;
    private static final int OP_ACK = 4;
    private static final int OP_ERROR = 5;
    private static final int OP_OACK = 6;

    private static final int DEFAULT_BLOCK = 512;
    private static final int WANTED_BLOCK = 1428;

    private final DatagramSocket socket;
    private final InetAddress server;
    private final int requestPort;
    private final int timeoutMillis;
    private final int retries;

    private int transferPort = -1;
    private final byte[] inBuffer = new byte[2048];

    public TftpClient(DatagramSocket socket, InetAddress server) {
        this(socket, server, 69, 1000, 15);
    }

    public TftpClient(DatagramSocket socket, InetAddress server, int requestPort,
                      int timeoutMillis, int retries) {
        this.socket = socket;
        this.server = server;
        this.requestPort = requestPort;
        this.timeoutMillis = timeoutMillis;
        this.retries = retries;
    }

    public void upload(String fileName, byte[] data, Listener listener) throws IOException {
        int blockSize;
        try {
            blockSize = start(fileName, true);
        } catch (ServerException e) {
            if (e.code != 8) {
                throw e;
            }
            // The server refuses options: ask again the classic way.
            transferPort = -1;
            blockSize = start(fileName, false);
        }

        int sent = 0;
        int block = 1;
        byte[] packet = new byte[blockSize + 4];
        while (true) {
            int length = Math.min(blockSize, data.length - sent);
            packet[0] = 0;
            packet[1] = OP_DATA;
            packet[2] = (byte) (block >>> 8);
            packet[3] = (byte) block;
            System.arraycopy(data, sent, packet, 4, length);
            boolean last = length < blockSize;
            try {
                exchange(packet, length + 4, transferPort, block & 0xFFFF);
            } catch (SocketTimeoutException e) {
                if (last) {
                    throw new IOException("أُرسل الملف كاملاً لكن لم يصل تأكيد آخر جزء. "
                            + "لا تفصل الكهرباء وانتظر 10 دقائق ثم تحقق من الجهاز.");
                }
                throw new IOException("انقطع الاتصال بالجهاز بعد إرسال " + sent + " بايت");
            }
            sent += length;
            listener.onProgress(sent, data.length);
            if (last) {
                return;
            }
            block++; // wraps around at 65535, which allows large files
        }
    }

    /** Sends the write request and returns the block size the server accepted. */
    private int start(String fileName, boolean withOptions) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.write(0);
        out.write(OP_WRQ);
        writeString(out, fileName);
        writeString(out, "octet");
        if (withOptions) {
            writeString(out, "blksize");
            writeString(out, Integer.toString(WANTED_BLOCK));
        }
        byte[] request = out.toByteArray();
        try {
            return exchange(request, request.length, requestPort, 0);
        } catch (SocketTimeoutException e) {
            throw new IOException("الجهاز لا يرد. تأكد أنه في وضع الاستعادة وأن IP الهاتف "
                    + "في نفس الشبكة.");
        }
    }

    private static void writeString(ByteArrayOutputStream out, String text) {
        byte[] bytes = text.getBytes(StandardCharsets.US_ASCII);
        out.write(bytes, 0, bytes.length);
        out.write(0);
    }

    /**
     * Sends a packet until the matching ACK arrives. Duplicate and stray packets are ignored
     * without resending. Returns the block size (only meaningful for the write request).
     */
    private int exchange(byte[] packet, int length, int port, int expectedBlock)
            throws IOException {
        boolean isRequest = transferPort < 0;
        for (int attempt = 0; attempt <= retries; attempt++) {
            if (Thread.currentThread().isInterrupted()) {
                throw new IOException("أُلغيت العملية");
            }
            socket.send(new DatagramPacket(packet, length, server, port));
            long deadline = System.nanoTime() + timeoutMillis * 1_000_000L;
            while (true) {
                long left = (deadline - System.nanoTime()) / 1_000_000L;
                if (left <= 0) {
                    break;
                }
                socket.setSoTimeout((int) left);
                DatagramPacket in = new DatagramPacket(inBuffer, inBuffer.length);
                try {
                    socket.receive(in);
                } catch (SocketTimeoutException e) {
                    break;
                }
                if (!in.getAddress().equals(server) || in.getLength() < 2
                        || (!isRequest && in.getPort() != transferPort)) {
                    continue;
                }
                int opcode = ((inBuffer[0] & 0xFF) << 8) | (inBuffer[1] & 0xFF);
                if (opcode == OP_ERROR && in.getLength() >= 4) {
                    int code = ((inBuffer[2] & 0xFF) << 8) | (inBuffer[3] & 0xFF);
                    int end = 4;
                    while (end < in.getLength() && inBuffer[end] != 0) {
                        end++;
                    }
                    throw new ServerException(code,
                            new String(inBuffer, 4, end - 4, StandardCharsets.US_ASCII));
                }
                if (opcode == OP_ACK && in.getLength() >= 4) {
                    int block = ((inBuffer[2] & 0xFF) << 8) | (inBuffer[3] & 0xFF);
                    if (block == expectedBlock) {
                        if (isRequest) {
                            transferPort = in.getPort();
                        }
                        return DEFAULT_BLOCK;
                    }
                }
                if (opcode == OP_OACK && isRequest) {
                    transferPort = in.getPort();
                    return parseBlockSize(Arrays.copyOfRange(inBuffer, 2, in.getLength()));
                }
            }
        }
        throw new SocketTimeoutException();
    }

    private static int parseBlockSize(byte[] options) throws IOException {
        String[] parts = new String(options, StandardCharsets.US_ASCII).split("\0");
        for (int i = 0; i + 1 < parts.length; i += 2) {
            if (parts[i].equalsIgnoreCase("blksize")) {
                try {
                    int size = Integer.parseInt(parts[i + 1]);
                    if (size >= 8 && size <= WANTED_BLOCK) {
                        return size;
                    }
                } catch (NumberFormatException ignored) {
                    // reported below
                }
                throw new IOException("رد غير صالح من الجهاز على حجم الكتلة");
            }
        }
        return DEFAULT_BLOCK;
    }
}
