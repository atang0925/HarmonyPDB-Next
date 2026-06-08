/**
 * IsiloDecompressor - decompression for the iSilo document format.
 *
 * ⚠️ STATUS: iSilo is a *proprietary* format with no published specification.
 * The implementation below is a reverse-engineering hypothesis for the
 * iSilo 1.x / 2.x high-compression scheme, which is an LZ77/LZSS family codec
 * very close to (but NOT identical to) PalmDOC. The exact control-byte ranges
 * and the back-reference bit packing differ between iSilo builds, so this MUST
 * be calibrated against real sample files (see README "校准 iSilo 解码器").
 *
 * The decoder is intentionally isolated behind a single static method so that
 * calibrating it never touches the PDB container layer or the UI.
 *
 * Sliding-window LZSS hypothesis:
 *   - The stream is a sequence of control bytes.
 *   - 0x00..0x08 : run of literal bytes (the count selects how many follow).
 *   - 0x09..0x7F : single literal byte.
 *   - 0x80..0xFF : a back-reference whose 2 bytes encode (distance, length)
 *                  into the already-decoded output (sliding window).
 *
 * If decoding produces obviously non-text output we still return whatever we
 * decoded; the caller (IsiloDocument) decides how to present it and the
 * diagnostics view lets us inspect raw records to refine the constants.
 */
export class IsiloDecompressor {
  // Tunable constants — adjust these against sample files during calibration.
  static readonly MIN_MATCH: number = 3;
  static readonly DISTANCE_BITS: number = 11; // window size = 2^11 = 2048

  /**
   * Attempt to decompress a single iSilo data record.
   * @param input raw (possibly compressed) record bytes
   * @param compressed whether record 0 flagged this stream as compressed
   */
  static decompress(input: Uint8Array, compressed: boolean): Uint8Array {
    if (!compressed) {
      return input;
    }
    const out: number[] = [];
    const n = input.length;
    let i = 0;
    const distMask = (1 << IsiloDecompressor.DISTANCE_BITS) - 1;

    while (i < n) {
      const c = input[i++];
      if (c <= 0x08) {
        // Literal run: the next `c` bytes are copied verbatim.
        for (let j = 0; j < c && i < n; j++) {
          out.push(input[i++]);
        }
      } else if (c <= 0x7F) {
        // Single literal byte.
        out.push(c);
      } else {
        // Back reference: combine this byte with the next to form a 16-bit
        // value, then split into distance + length. The split below mirrors
        // the PalmDOC packing as a starting point for calibration.
        if (i >= n) {
          break;
        }
        const c2 = input[i++];
        const pair = ((c & 0x7F) << 8) | c2;
        const length = (pair & ((1 << (15 - IsiloDecompressor.DISTANCE_BITS)) - 1)) + IsiloDecompressor.MIN_MATCH;
        const distance = (pair >> (15 - IsiloDecompressor.DISTANCE_BITS)) & distMask;
        if (distance === 0) {
          // Treat as a literal to avoid an infinite copy from nowhere.
          out.push(c);
          out.push(c2);
          continue;
        }
        let src = out.length - distance;
        for (let j = 0; j < length; j++) {
          out.push(src >= 0 && src < out.length ? out[src] : 0x20);
          src++;
        }
      }
    }
    const result = new Uint8Array(out.length);
    for (let k = 0; k < out.length; k++) {
      result[k] = out[k] & 0xFF;
    }
    return result;
  }
}
