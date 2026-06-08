/**
 * ByteReader - big-endian binary reader for PDB / iSilo parsing.
 *
 * Palm Database files store all multi-byte integers in big-endian (network)
 * byte order, so every read helper here defaults to big-endian.
 */
export class ByteReader {
  private view: DataView;
  private bytes: Uint8Array;
  public offset: number = 0;

  constructor(buffer: Uint8Array) {
    this.bytes = buffer;
    this.view = new DataView(buffer.buffer, buffer.byteOffset, buffer.byteLength);
  }

  get length(): number {
    return this.bytes.byteLength;
  }

  seek(position: number): void {
    this.offset = position;
  }

  remaining(): number {
    return this.bytes.byteLength - this.offset;
  }

  readU8(): number {
    const v = this.view.getUint8(this.offset);
    this.offset += 1;
    return v;
  }

  readU16(): number {
    const v = this.view.getUint16(this.offset, false);
    this.offset += 2;
    return v;
  }

  readU32(): number {
    const v = this.view.getUint32(this.offset, false);
    this.offset += 4;
    return v;
  }

  readBytes(count: number): Uint8Array {
    const slice = this.bytes.subarray(this.offset, this.offset + count);
    this.offset += count;
    return slice;
  }

  /** Read `count` bytes and decode them as a Latin-1 string (1 byte = 1 char). */
  readLatin1(count: number): string {
    return ByteReader.decodeLatin1(this.readBytes(count));
  }

  peekU8(position: number): number {
    return this.view.getUint8(position);
  }

  static decodeLatin1(b: Uint8Array): string {
    let s = '';
    for (let i = 0; i < b.length; i++) {
      s += String.fromCharCode(b[i]);
    }
    return s;
  }

  /** Decode bytes as a null-terminated Latin-1 string. */
  static cString(b: Uint8Array): string {
    let end = b.length;
    for (let i = 0; i < b.length; i++) {
      if (b[i] === 0) {
        end = i;
        break;
      }
    }
    let s = '';
    for (let i = 0; i < end; i++) {
      s += String.fromCharCode(b[i]);
    }
    return s;
  }
}
