#!/usr/bin/env python3
"""مقارنة بايناريين من نفس الكوميت، مع تجاهل LC_UUID بس.

بند ٢٥٧: نفس الكوميت لازم يطلع نفس الملف. الـlinker بيحط UUID جديد في كل ربط، فالمقارنة الخام
بتفشل دايمًا. الحل القديم كان `-Wl,-no_uuid` — وده شال الـload command من البايناري اللي بيتشحن،
وiOS بيرفض يشغّل أي Mach-O بلا LC_UUID:

    dlopen(...): tried: '.../Sufra' (missing LC_UUID load command)

يعني التطبيق على الجهاز بيقفل قبل أول سطر Swift (شاشة سودا وبعدها الرئيسية). فالمقارنة هنا
بتصفّر الـ16 بايت اللي جوّه LC_UUID في النسختين، وبعدها بتقارن: كل حاجة تانية لازم تتطابق.

الاستخدام:
    python3 tools/macho_uuid_compare.py first-binary second-binary
بيرجع 0 لو متطابقين بعد التصفير، و1 لو مختلفين، و2 لو أحد الملفين مش Mach-O 64-bit.
"""
import hashlib
import struct
import sys

MH_MAGIC_64 = 0xFEEDFACF
LC_UUID = 0x1B


def normalised(path):
    """البايناري بايتات، والـUUID جوّه LC_UUID مصفَّر. بيرفع ValueError لو مش Mach-O 64."""
    with open(path, 'rb') as handle:
        data = bytearray(handle.read())
    if len(data) < 32 or struct.unpack('<I', data[:4])[0] != MH_MAGIC_64:
        raise ValueError('not a 64-bit little-endian Mach-O: ' + path)
    offset = 32
    for _ in range(struct.unpack('<I', data[16:20])[0]):
        command, size = struct.unpack('<II', data[offset:offset + 8])
        if command == LC_UUID:
            data[offset + 8:offset + 24] = b'\0' * 16
        offset += size
    return bytes(data)


def main(argv):
    if len(argv) != 3:
        print('usage: macho_uuid_compare.py first-binary second-binary', file=sys.stderr)
        return 2
    try:
        first = normalised(argv[1])
        second = normalised(argv[2])
    except ValueError as problem:
        print(str(problem), file=sys.stderr)
        return 2
    a = hashlib.sha256(first).hexdigest()
    b = hashlib.sha256(second).hexdigest()
    print('first  =', a)
    print('second =', b)
    if a != b:
        print('the same commit built twice is not the same binary (UUID aside)', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
