#!/usr/bin/env python3
"""Give the CPM GPIO controller the layout of the Android 17 beta firmware.

Its device tree reserves pads 0-7, the GrapheneOS one only pads 0-5. The
driver reads every pad that is not reserved, so drop pads 6 and 7. The tree
is edited in place, removed cells become FDT_NOP.
"""
import struct
import sys

NODE = b"pinctrl@5280000"
PADS = 2


def edit(image, base):
    size, struct_off, strings = struct.unpack_from(">3I", image, base + 4)
    pos, depth, node, done = base + struct_off, 0, 0, set()

    def cells(at, length):
        return list(struct.unpack_from(f">{length // 4}I", image, at))

    while True:
        token = struct.unpack_from(">I", image, pos)[0]
        pos += 4
        if token == 1:
            end = image.index(b"\0", pos)
            depth += 1
            if depth == 2 and image[pos:end] == NODE:
                node = depth
            pos = (end + 4) & ~3
        elif token == 2:
            node = 0 if node == depth else node
            depth -= 1
        elif token == 3:
            length, name = struct.unpack_from(">2I", image, pos)
            start = base + strings + name
            name = bytes(image[start:image.index(b"\0", start)])
            data, following = pos + 8, (pos + 8 + length + 3) & ~3
            if node == depth and node:
                values = cells(data, length) if length % 4 == 0 else []
                if name == b"gpio-reserved-ranges":
                    assert values == [0, 6], values
                    struct.pack_into(">2I", image, data, 0, 8)
                    done.add(name)
                elif name in (b"irq-pad-mapping", b"interrupts"):
                    width = 4 if name == b"interrupts" else 1
                    if width == 1:
                        assert values[:PADS] == [6, 7], values
                    drop = PADS * width
                    kept = values[drop:]
                    struct.pack_into(">I", image, pos, len(kept) * 4)
                    struct.pack_into(f">{len(values)}I", image, data, *kept, *[4] * drop)
                    done.add(name)
                else:
                    assert name != b"interrupts-extended"
            pos = following
        elif token == 9:
            break
    assert len(done) == 3, done
    return size


path = sys.argv[1]
image = bytearray(open(path, "rb").read())
trees = pos = 0
while (pos := image.find(b"\xd0\x0d\xfe\xed", pos)) >= 0:
    size = struct.unpack_from(">I", image, pos + 4)[0]
    if size > 100000 and pos + size <= len(image):
        edit(image, pos)
        trees += 1
        pos += size
    else:
        pos += 4
assert trees == 2, trees
open(path, "wb").write(image)
print(f"{path}: {trees} device trees changed")
