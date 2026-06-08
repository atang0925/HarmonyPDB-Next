/**
 * PalmDoc (a.k.a. "DOC", creator "REAd", type "TEXt") decompression.
 *
 * This is a fully documented, public format and is implemented exactly here.
 * It serves two purposes:
 *   1. The app can open ordinary PalmDOC .pdb files out of the box.
 *   2. It exercises the whole parse -> decompress -> render pipeline so we can
 *      validate the UI before the proprietary iSilo decoder is calibrated.
 *
 * Compression scheme (LZ77 variant):
 *   byte 0x00          -> literal 0x00
 *   byte 0x01..0x08    -> copy that many following bytes literally
 *   byte 0x09..0x7F    -> literal ASCII byte
 *   byte 0x80..0xBF    -> 2-byte sequence encoding a (distance, length) back ref
 *   byte 0xC0..0xFF    -> a space (0x20) followed by (byte XOR 0x80)
 */
export class PalmDoc {
  /** record 0 compression field: 1 = uncompressed, 2 = PalmDOC compressed. */
  static decompress(input: Uint8Array): Uint8Array {
    const out: number[] = [];
    const n = input.length;
    let i = 0;
    while (i < n) {
      const c = input[i++];
      if (c === 0x00) {
        out.push(0x00);
      } else if (c <= 0x08) {
        for (let j = 0; j < c && i < n; j++) {
          out.push(input[i++]);
        }
      } else if (c <= 0x7F) {
        out.push(c);
      } else if (c >= 0xC0) {
        out.push(0x20);
        out.push(c ^ 0x80);
      } else {
        // 0x80..0xBF : two-byte distance/length pair
        if (i >= n) {
          break;
        }
        const c2 = input[i++];
        const pair = (c << 8) | c2;
        const distance = (pair >> 3) & 0x07FF;
        const length = (pair & 0x07) + 3;
        if (distance === 0) {
          break;
        }
        let src = out.length - distance;
        for (let j = 0; j < length; j++) {
          out.push(src >= 0 && src < out.length ? out[src] : 0x20);
          src++;
        }
      }
    }
    return PalmDoc.toBytes(out);
  }

  private static toBytes(arr: number[]): Uint8Array {
    const result = new Uint8Array(arr.length);
    for (let i = 0; i < arr.length; i++) {
      result[i] = arr[i] & 0xFF;
    }
    return result;
  }
}

/** Header stored in PalmDOC record 0 (16 bytes). */
export class PalmDocHeader {
  compression: number = 0;  // 1 = none, 2 = palmdoc
  textLength: number = 0;
  recordCount: number = 0;
  recordSize: number = 0;

  static parse(record0: Uint8Array): PalmDocHeader {
    const h = new PalmDocHeader();
    if (record0.byteLength >= 12) {
      h.compression = (record0[0] << 8) | record0[1];
      h.textLength = (record0[4] << 24) | (record0[5] << 16) | (record0[6] << 8) | record0[7];
      h.recordCount = (record0[8] << 8) | record0[9];
      h.recordSize = (record0[10] << 8) | record0[11];
    }
    return h;
  }
}
