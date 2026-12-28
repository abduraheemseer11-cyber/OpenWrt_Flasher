package com.almakhdhi.uispmobile

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.SocketTimeoutException

class MainActivity : FlutterActivity() {
    private val channelName = "com.almakhdhi.uispmobile/recovery"
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            if (call.method == "probeRecovery") {
                val ip = call.argument<String>("ip") ?: "192.168.1.20"
                Thread {
                    try {
                        val detected = TftpWriter.probe(ip)
                        runOnUiThread { result.success(detected) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("RECOVERY_PROBE_FAILED", e.message ?: "Probe failed", null) }
                    }
                }.start()
            } else if (call.method == "tftpUpload") {
                val ip = call.argument<String>("ip") ?: ""
                val path = call.argument<String>("path") ?: ""
                val filename = call.argument<String>("filename") ?: "firmware.bin"
                Thread {
                    try {
                        val file = File(path)
                        if (!file.isFile || !file.canRead()) throw IllegalArgumentException("Firmware file cannot be read")
                        val message = TftpWriter.upload(ip, file, filename)
                        runOnUiThread { result.success(message) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("TFTP_UPLOAD_FAILED", e.message ?: e.javaClass.simpleName, null) }
                    }
                }.start()
            } else result.notImplemented()
        }
    }
}

private object TftpWriter {
    private const val PORT = 69
    private const val BLOCK_SIZE = 512
    private const val TIMEOUT_MS = 4000
    private const val RETRIES = 5

    // Harmless TFTP Read Request probe: it never writes firmware.
    // A TFTP ERROR or DATA response confirms that a TFTP service answered.
    fun probe(host: String): Boolean {
        val address = InetAddress.getByName(host)
        DatagramSocket().use { socket ->
            socket.soTimeout = 1800
            val name = "uisp-mobile-probe.bin"
            val request = byteArrayOf(0, 1) + name.toByteArray(Charsets.US_ASCII) +
                byteArrayOf(0) + "octet".toByteArray(Charsets.US_ASCII) + byteArrayOf(0)
            socket.send(DatagramPacket(request, request.size, address, PORT))
            return try {
                val data = ByteArray(516)
                val reply = DatagramPacket(data, data.size)
                socket.receive(reply)
                reply.address == address && reply.length >= 4 &&
                    data[0].toInt() == 0 && (data[1].toInt() == 5 || data[1].toInt() == 3)
            } catch (_: SocketTimeoutException) { false }
        }
    }

    fun upload(host: String, file: File, remoteName: String): String {
        val address = InetAddress.getByName(host)
        DatagramSocket().use { socket ->
            socket.soTimeout = TIMEOUT_MS
            val request = byteArrayOf(0, 2) + remoteName.toByteArray(Charsets.US_ASCII) + byteArrayOf(0) + "octet".toByteArray(Charsets.US_ASCII) + byteArrayOf(0)
            socket.send(DatagramPacket(request, request.size, address, PORT))

            // ✅ استخراج البايتات من DatagramPacket قبل استخدامها
            val firstPacket = receiveWithRetry(socket, request, address, PORT)
            val firstBytes = firstPacket.data
            val firstLen = firstPacket.length

            if (firstLen >= 4 && firstBytes[0].toInt() == 0 && firstBytes[1].toInt() == 5) {
                val msg = String(firstBytes, 4, firstLen - 4, Charsets.UTF_8)
                throw IllegalStateException("TFTP server rejected request: $msg")
            }
            if (!isAck(firstBytes, firstLen, 0)) throw IllegalStateException("Unexpected TFTP response; expected ACK block 0")

            val serverAddress = firstPacket.address
            val serverPort = firstPacket.port

            var block = 1
            file.inputStream().buffered().use { input ->
                var finished = false
                while (!finished) {
                    val data = ByteArray(BLOCK_SIZE)
                    var actual = 0
                    while (actual < BLOCK_SIZE) {
                        val count = input.read(data, actual, BLOCK_SIZE - actual)
                        if (count < 0) break
                        if (count > 0) actual += count
                    }
                    val packet = ByteArray(4 + actual)
                    packet[0] = 0; packet[1] = 3
                    packet[2] = ((block shr 8) and 0xff).toByte(); packet[3] = (block and 0xff).toByte()
                    if (actual > 0) System.arraycopy(data, 0, packet, 4, actual)
                    var acked = false
                    var attempt = 0
                    while (!acked && attempt < RETRIES) {
                        socket.send(DatagramPacket(packet, packet.size, serverAddress, serverPort))
                        try {
                            val response = ByteArray(516)
                            val reply = DatagramPacket(response, response.size)
                            socket.receive(reply)
                            if (reply.address != serverAddress || reply.port != serverPort) continue
                            if (reply.length >= 4 && response[1].toInt() == 5) {
                                throw IllegalStateException("TFTP error: " + String(response, 4, reply.length - 4, Charsets.UTF_8))
                            }
                            if (isAck(response, reply.length, block)) acked = true
                        } catch (_: SocketTimeoutException) { attempt++ }
                    }
                    if (!acked) throw SocketTimeoutException("No ACK for TFTP block $block after $RETRIES attempts")
                    finished = actual < BLOCK_SIZE
                    block = (block + 1) and 0xffff
                    if (block == 0) block = 1
                }
            }
            return "TFTP transfer completed (${file.length()} bytes). Verify device reboot/status before disconnecting."
        }
    }

    private fun receiveWithRetry(socket: DatagramSocket, packet: ByteArray, address: InetAddress, port: Int): DatagramPacket {
        var attempt = 0
        while (attempt < RETRIES) {
            try {
                val data = ByteArray(516)
                val reply = DatagramPacket(data, data.size)
                socket.receive(reply)
                if (reply.address == address) return reply
            } catch (_: SocketTimeoutException) { attempt++ }
            if (attempt < RETRIES) socket.send(DatagramPacket(packet, packet.size, address, port))
        }
        throw SocketTimeoutException("No response from TFTP recovery service at $address:$port")
    }

    private fun isAck(data: ByteArray, length: Int, block: Int): Boolean =
        length >= 4 && data[0].toInt() == 0 && data[1].toInt() == 4 &&
            (data[2].toInt() and 0xff) == ((block shr 8) and 0xff) && (data[3].toInt() and 0xff) == (block and 0xff)
}
