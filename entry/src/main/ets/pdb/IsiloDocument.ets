import { PdbFile } from './PdbFile';
import { IsiloDecompressor } from './IsiloDecompressor';
import { TextExtractor } from './TextExtractor';
import { ParsedDocument } from './DocumentModel';

/**
 * IsiloDocument - decode an iSilo .pdb into readable text.
 *
 * iSilo document layout (1.x / 2.x, reverse-engineered):
 *   record 0       -> document header (version, flags, record index, ...)
 *   record 1..N-1  -> compressed text/markup blocks
 *
 * Because the binary header layout is not officially published, we read the
 * fields we are confident about, decompress each data record with the
 * (calibratable) IsiloDecompressor, and then extract readable text. Everything
 * we learn about a sample is also written to `diagnostics` for refinement.
 */
export class IsiloDocument {
  static parse(pdb: PdbFile): ParsedDocument {
    const doc = new ParsedDocument();
    doc.format = 'iSilo';
    doc.title = pdb.name;

    const header = IsiloDocument.parseHeader(pdb);
    doc.diagnostics = IsiloDocument.buildDiagnostics(pdb, header);

    // Decompress every data record (skip record 0 = header) and join.
    const parts: Uint8Array[] = [];
    let totalLen = 0;
    for (let i = 1; i < pdb.recordCount; i++) {
      const raw = pdb.getRecord(i);
      const decoded = IsiloDecompressor.decompress(raw, header.compressed);
      parts.push(decoded);
      totalLen += decoded.byteLength;
    }

    const merged = new Uint8Array(totalLen);
    let pos = 0;
    for (let i = 0; i < parts.length; i++) {
      merged.set(parts[i], pos);
      pos += parts[i].byteLength;
    }

    const decodedText = TextExtractor.decode(merged);
    const readable = TextExtractor.cleanReadable(decodedText);
    const ratio = TextExtractor.readableRatio(decodedText);

    doc.text = readable;
    doc.success = ratio > 0.6 && readable.length > 0;
    if (!doc.success) {
      doc.warning =
        'iSilo 正文解码尚未校准：当前可读字符比例约 ' +
        Math.round(ratio * 100) +
        '%。请在 README 指引下提供样本文件以校准解码器。下方为原始诊断信息。';
    }
    return doc;
  }

  /** Best-effort parse of the iSilo record-0 header. */
  private static parseHeader(pdb: PdbFile): IsiloHeader {
    const h = new IsiloHeader();
    const r0 = pdb.getRecord(0);
    if (r0.byteLength >= 4) {
      h.version = (r0[0] << 8) | r0[1];
      h.flags = (r0[2] << 8) | r0[3];
      // iSilo flags the high-compression mode in the header; default to true.
      h.compressed = true;
      h.headerBytes = r0.byteLength;
    }
    return h;
  }

  private static buildDiagnostics(pdb: PdbFile, header: IsiloHeader): string {
    const lines: string[] = [];
    lines.push('=== PDB 头部 ===');
    lines.push('名称(name): ' + pdb.name);
    lines.push('类型(type): ' + pdb.type + '  创建者(creator): ' + pdb.creator);
    lines.push('版本(version): ' + pdb.version);
    lines.push('记录数(records): ' + pdb.recordCount);
    lines.push('文件大小(bytes): ' + pdb.totalSize);
    lines.push('');
    lines.push('=== iSilo 头部(记录0, 实验解析) ===');
    lines.push('header version: 0x' + header.version.toString(16));
    lines.push('header flags:   0x' + header.flags.toString(16));
    lines.push('header bytes:   ' + header.headerBytes);
    lines.push('');
    lines.push('=== 记录表(前 12 条) ===');
    const max = Math.min(12, pdb.recordCount);
    for (let i = 0; i < max; i++) {
      const e = pdb.records[i];
      lines.push('#' + i + '  offset=' + e.offset + '  size=' + e.size + '  attr=0x' + e.attributes.toString(16));
    }
    return lines.join('\n');
  }
}

class IsiloHeader {
  version: number = 0;
  flags: number = 0;
  compressed: boolean = true;
  headerBytes: number = 0;
}
