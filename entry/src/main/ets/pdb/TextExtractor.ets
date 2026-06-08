import { util } from '@kit.ArkTS';

/**
 * TextExtractor - turn decoded (decompressed) document bytes into readable text.
 *
 * iSilo content is interleaved with inline markup/control bytes. Until the full
 * markup grammar is calibrated against samples, we extract the readable run-text
 * and drop obvious control bytes, while keeping the structure good enough to read.
 */
export class TextExtractor {
  /** Decode bytes as UTF-8, falling back to Latin-1 when UTF-8 looks broken. */
  static decode(bytes: Uint8Array): string {
    const utf8 = TextExtractor.tryUtf8(bytes);
    if (utf8 !== null && !TextExtractor.looksBroken(utf8)) {
      return utf8;
    }
    return TextExtractor.latin1(bytes);
  }

  private static tryUtf8(bytes: Uint8Array): string | null {
    try {
      const decoder = util.TextDecoder.create('utf-8', { fatal: false, ignoreBOM: true });
      return decoder.decodeWithStream(bytes, { stream: false });
    } catch (e) {
      return null;
    }
  }

  private static latin1(bytes: Uint8Array): string {
    let s = '';
    for (let i = 0; i < bytes.length; i++) {
      s += String.fromCharCode(bytes[i]);
    }
    return s;
  }

  /** Heuristic: a decode that is mostly replacement chars is probably wrong. */
  private static looksBroken(s: string): boolean {
    if (s.length === 0) {
      return false;
    }
    let bad = 0;
    for (let i = 0; i < s.length; i++) {
      if (s.charCodeAt(i) === 0xFFFD) {
        bad++;
      }
    }
    return bad / s.length > 0.08;
  }

  /**
   * Keep human-readable characters: printable text, whitespace and CJK/extended
   * ranges; strip low control bytes that are markup/format codes.
   */
  static cleanReadable(s: string): string {
    let out = '';
    for (let i = 0; i < s.length; i++) {
      const ch = s.charCodeAt(i);
      if (ch === 0x09 || ch === 0x0A || ch === 0x0D) {
        out += s.charAt(i);
      } else if (ch >= 0x20 && ch !== 0x7F) {
        out += s.charAt(i);
      } else {
        // control byte -> treat as a soft separator so words don't glue together
        if (out.length > 0 && out.charAt(out.length - 1) !== '\n' && out.charAt(out.length - 1) !== ' ') {
          out += ' ';
        }
      }
    }
    // Collapse excessive blank lines.
    return out.replace(/\n{3,}/g, '\n\n').trim();
  }

  /** Fraction of characters that are plausible readable text (0..1). */
  static readableRatio(s: string): number {
    if (s.length === 0) {
      return 0;
    }
    let good = 0;
    for (let i = 0; i < s.length; i++) {
      const ch = s.charCodeAt(i);
      const isWhitespace = ch === 0x09 || ch === 0x0A || ch === 0x0D || ch === 0x20;
      const isAscii = ch >= 0x21 && ch <= 0x7E;
      const isExtended = ch >= 0xA0 && ch !== 0xFFFD;
      if (isWhitespace || isAscii || isExtended) {
        good++;
      }
    }
    return good / s.length;
  }
}
