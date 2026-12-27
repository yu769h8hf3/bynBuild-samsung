package com.example.home_lock_studio

import java.io.File
import java.io.RandomAccessFile
import java.nio.charset.Charset

/**
 * Lightweight, dependency-free extractor for embedded MP3 lyrics (ID3v2 USLT & SYLT),
 * matching how Samsung Music reads lyrics already stored inside audio files.
 */
object EmbeddedLyricsExtractor {
    fun extract(file: File): String {
        if (!file.exists() || file.length() < 16) return ""
        return try {
            RandomAccessFile(file, "r").use { raf ->
                val header = ByteArray(10)
                if (raf.read(header) != 10) return ""
                // Check "ID3" magic header
                if (header[0] != 'I'.code.toByte() ||
                    header[1] != 'D'.code.toByte() ||
                    header[2] != '3'.code.toByte()
                ) {
                    return ""
                }
                val majorVersion = header[3].toInt() and 0xFF
                if (majorVersion !in 3..4) return ""
                val tagSize = readSynchsafeInt(header, 6).coerceAtMost((file.length() - 10).toInt())
                if (tagSize <= 0) return ""
                // Safety cap: read up to 2 MB of ID3 header metadata
                val maxRead = tagSize.coerceAtMost(2 * 1024 * 1024)
                val tagData = ByteArray(maxRead)
                raf.readFully(tagData)

                var pos = 0
                // Skip optional extended header
                val flags = header[5].toInt() and 0xFF
                if ((flags and 0x40) != 0 && pos + 4 <= tagData.size) {
                    val extSize = if (majorVersion == 4) {
                        readSynchsafeInt(tagData, pos)
                    } else {
                        readBigEndianInt(tagData, pos)
                    }
                    pos += if (majorVersion == 4) extSize else (extSize + 4)
                }

                var usltResult = ""
                var syltResult = ""

                while (pos + 10 <= tagData.size) {
                    val id = String(tagData, pos, 4, Charsets.ISO_8859_1)
                    if (id.all { it.code == 0 }) break
                    val frameSize = if (majorVersion == 4) {
                        readSynchsafeInt(tagData, pos + 4)
                    } else {
                        readBigEndianInt(tagData, pos + 4)
                    }
                    pos += 10
                    if (frameSize <= 0 || pos + frameSize > tagData.size) break

                    if (id == "SYLT" && syltResult.isEmpty()) {
                        syltResult = parseSylt(tagData, pos, frameSize)
                    } else if (id == "USLT" && usltResult.isEmpty()) {
                        usltResult = parseUslt(tagData, pos, frameSize)
                    }
                    if (syltResult.isNotEmpty() && usltResult.isNotEmpty()) break
                    pos += frameSize
                }

                // Prefer timed SYLT (LRC format) when available, otherwise USLT
                when {
                    syltResult.isNotBlank() -> syltResult
                    usltResult.isNotBlank() -> usltResult
                    else -> ""
                }
            }
        } catch (_: Exception) {
            ""
        }
    }

    private fun parseUslt(data: ByteArray, start: Int, len: Int): String {
        if (len < 5) return ""
        val enc = data[start].toInt() and 0xFF
        val charset = charsetForEncoding(enc)
        val isWide = (enc == 1 || enc == 2)
        // Skip encoding(1) + language(3)
        val descStart = start + 4
        val end = start + len
        val termEnd = findTerminatorEnd(data, descStart, end, isWide)
        if (termEnd >= end) return ""
        val raw = decodeSmart(data, termEnd, end - termEnd, enc, charset)
        return raw.replace("\uFEFF", "").replace("\r\n", "\n").replace("\r", "\n").trim()
    }

    private fun parseSylt(data: ByteArray, start: Int, len: Int): String {
        if (len < 7) return ""
        val enc = data[start].toInt() and 0xFF
        val charset = charsetForEncoding(enc)
        val isWide = (enc == 1 || enc == 2)
        val timeFormat = data[start + 4].toInt() and 0xFF // 2 = milliseconds
        if (timeFormat != 2) return ""
        val end = start + len
        // Skip encoding(1) + lang(3) + timeFormat(1) + contentType(1)
        var pos = findTerminatorEnd(data, start + 6, end, isWide)
        val sb = StringBuilder()
        while (pos < end) {
            val textEnd = findTerminatorStart(data, pos, end, isWide)
            val afterTerm = if (isWide) textEnd + 2 else textEnd + 1
            if (afterTerm + 4 > end) break
            val text = decodeSmart(data, pos, (textEnd - pos).coerceAtLeast(0), enc, charset)
                .replace("\uFEFF", "")
                .replace("\r", " ")
                .replace("\n", " ")
                .trim()
            val ms = readBigEndianInt(data, afterTerm).coerceAtLeast(0)
            if (text.isNotEmpty()) {
                val min = ms / 60000
                val sec = (ms % 60000) / 1000
                val cs = (ms % 1000) / 10
                sb.append(String.format("[%02d:%02d.%02d]%s\n", min, sec, cs, text))
            }
            pos = afterTerm + 4
        }
        return sb.toString().trim()
    }

    private fun decodeSmart(data: ByteArray, offset: Int, len: Int, enc: Int, charset: Charset): String {
        if (len <= 0) return ""
        // Many JP/KR/CN/RU/AR/ID MP3s tag UTF-8 bytes as ISO-8859-1 (enc == 0).
        // If it validates cleanly as UTF-8 and contains multi-byte chars, decode as UTF-8!
        if (enc == 0 && looksLikeUtf8(data, offset, len)) {
            return String(data, offset, len, Charsets.UTF_8)
        }
        return String(data, offset, len, charset)
    }

    private fun looksLikeUtf8(data: ByteArray, offset: Int, len: Int): Boolean {
        var i = offset
        val end = offset + len
        var sawMultibyte = false
        while (i < end) {
            val b = data[i].toInt() and 0xFF
            when {
                b <= 0x7F -> i++
                b in 0xC2..0xDF -> {
                    if (i + 1 >= end || (data[i + 1].toInt() and 0xC0) != 0x80) return false
                    sawMultibyte = true
                    i += 2
                }
                b in 0xE0..0xEF -> {
                    if (i + 2 >= end ||
                        (data[i + 1].toInt() and 0xC0) != 0x80 ||
                        (data[i + 2].toInt() and 0xC0) != 0x80
                    ) return false
                    sawMultibyte = true
                    i += 3
                }
                b in 0xF0..0xF4 -> {
                    if (i + 3 >= end ||
                        (data[i + 1].toInt() and 0xC0) != 0x80 ||
                        (data[i + 2].toInt() and 0xC0) != 0x80 ||
                        (data[i + 3].toInt() and 0xC0) != 0x80
                    ) return false
                    sawMultibyte = true
                    i += 4
                }
                else -> return false
            }
        }
        return sawMultibyte
    }

    private fun charsetForEncoding(enc: Int): Charset = when (enc) {
        1 -> Charsets.UTF_16
        2 -> Charsets.UTF_16BE
        3 -> Charsets.UTF_8
        else -> Charsets.ISO_8859_1
    }

    private fun findTerminatorStart(data: ByteArray, start: Int, end: Int, isWide: Boolean): Int {
        var i = start
        if (isWide) {
            while (i + 1 < end) {
                if (data[i].toInt() == 0 && data[i + 1].toInt() == 0) return i
                i += 2
            }
        } else {
            while (i < end) {
                if (data[i].toInt() == 0) return i
                i++
            }
        }
        return end
    }

    private fun findTerminatorEnd(data: ByteArray, start: Int, end: Int, isWide: Boolean): Int {
        val t = findTerminatorStart(data, start, end, isWide)
        return (if (isWide) t + 2 else t + 1).coerceAtMost(end)
    }

    private fun readSynchsafeInt(data: ByteArray, offset: Int): Int {
        return ((data[offset].toInt() and 0x7F) shl 21) or
            ((data[offset + 1].toInt() and 0x7F) shl 14) or
            ((data[offset + 2].toInt() and 0x7F) shl 7) or
            (data[offset + 3].toInt() and 0x7F)
    }

    private fun readBigEndianInt(data: ByteArray, offset: Int): Int {
        return ((data[offset].toInt() and 0xFF) shl 24) or
            ((data[offset + 1].toInt() and 0xFF) shl 16) or
            ((data[offset + 2].toInt() and 0xFF) shl 8) or
            (data[offset + 3].toInt() and 0xFF)
    }
}
