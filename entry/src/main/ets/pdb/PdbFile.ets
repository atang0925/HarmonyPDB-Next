import { ByteReader } from './ByteReader';

/**
 * One entry in the PDB record list. Each entry is 8 bytes on disk:
 *   offset (u32) | attributes (u8) | uniqueId (u24)
 */
export class PdbRecordEntry {
  offset: number = 0;
  attributes: number = 0;
  uniqueId: number = 0;
  size: number = 0;
}

/**
 * PdbFile - parser for the generic Palm Database (PDB) container format.
 *
 * This layer is format-agnostic: it only understands the 78-byte header and
 * the record list. Document-specific decoders (iSilo, PalmDoc, ...) consume
 * the raw records exposed by getRecord().
 *
 * Header layout (78 bytes total):
 *   0   32  name (null padded)
 *   32  2   attributes
 *   34  2   version
 *   36  4   creationDate
 *   40  4   modificationDate
 *   44  4   lastBackupDate
 *   48  4   modificationNumber
 *   52  4   appInfoId
 *   56  4   sortInfoId
 *   60  4   type (4 char signature)
 *   64  4   creator (4 char signature)
 *   68  4   uniqueIdSeed
 *   72  4   nextRecordListId
 *   76  2   numRecords
 *   78  ..  record list (numRecords * 8 bytes)
 */
export class PdbFile {
  name: string = '';
  attributes: number = 0;
  version: number = 0;
  creationDate: number = 0;
  modificationDate: number = 0;
  type: string = '';
  creator: string = '';
  appInfoId: number = 0;
  sortInfoId: number = 0;
  numRecords: number = 0;
  records: PdbRecordEntry[] = [];
  private data: Uint8Array;

  constructor(buffer: ArrayBuffer) {
    this.data = new Uint8Array(buffer);
    this.parseHeader();
  }

  private parseHeader(): void {
    if (this.data.byteLength < 78) {
      throw new Error('文件过小，不是有效的 PDB 文件');
    }
    const r = new ByteReader(this.data);
    this.name = ByteReader.cString(r.readBytes(32));
    this.attributes = r.readU16();
    this.version = r.readU16();
    this.creationDate = r.readU32();
    this.modificationDate = r.readU32();
    r.readU32(); // lastBackupDate
    r.readU32(); // modificationNumber
    this.appInfoId = r.readU32();
    this.sortInfoId = r.readU32();
    this.type = r.readLatin1(4);
    this.creator = r.readLatin1(4);
    r.readU32(); // uniqueIdSeed
    r.readU32(); // nextRecordListId
    this.numRecords = r.readU16();

    const maxRecords = Math.floor((this.data.byteLength - 78) / 8);
    if (this.numRecords > maxRecords) {
      this.numRecords = maxRecords;
    }

    for (let i = 0; i < this.numRecords; i++) {
      const e = new PdbRecordEntry();
      e.offset = r.readU32();
      e.attributes = r.readU8();
      e.uniqueId = (r.readU8() << 16) | (r.readU8() << 8) | r.readU8();
      this.records.push(e);
    }

    // Compute each record's size from the gap to the next record offset.
    for (let i = 0; i < this.records.length; i++) {
      const start = this.records[i].offset;
      const end = (i + 1 < this.records.length) ? this.records[i + 1].offset : this.data.byteLength;
      this.records[i].size = Math.max(0, end - start);
    }
  }

  get recordCount(): number {
    return this.records.length;
  }

  /** Return the raw bytes of record `index` (a view into the original buffer). */
  getRecord(index: number): Uint8Array {
    if (index < 0 || index >= this.records.length) {
      return new Uint8Array(0);
    }
    const e = this.records[index];
    const start = Math.min(e.offset, this.data.byteLength);
    const end = Math.min(e.offset + e.size, this.data.byteLength);
    return this.data.subarray(start, end);
  }

  get totalSize(): number {
    return this.data.byteLength;
  }
}
