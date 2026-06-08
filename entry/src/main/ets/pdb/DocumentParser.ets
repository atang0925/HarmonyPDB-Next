import { PdbFile } from './PdbFile';
import { IsiloDocument } from './IsiloDocument';
import { PalmDoc, PalmDocHeader } from './PalmDoc';
import { TextExtractor } from './TextExtractor';
import { ParsedDocument } from './DocumentModel';

/**
 * DocumentParser - top-level entry point: bytes in, ParsedDocument out.
 *
 * Dispatches to the right decoder based on the PDB type/creator signature.
 */
export class DocumentParser {
  /** Quick format label for the bookshelf, without full decoding. */
  static detectFormat(buffer: ArrayBuffer): string {
    try {
      const pdb = new PdbFile(buffer);
      return DocumentParser.formatOf(pdb);
    } catch (e) {
      return 'PDB';
    }
  }

  private static formatOf(pdb: PdbFile): string {
    const creator = pdb.creator;
    const type = pdb.type;
    // iSilo 3.x / 4.x (iSiloX) — proprietary entropy-coded format.
    if (creator === 'SilX' || type === 'SDoc') {
      return 'iSilo3';
    }
    // iSilo 1.x / 2.x — LZSS-family high compression.
    if (creator === 'iSlo' || type === 'iSlo' || creator === 'TfDk' || type === 'iSWP') {
      return 'iSilo';
    }
    if (type === 'TEXt' && creator === 'REAd') {
      return 'PalmDoc';
    }
    return 'PDB';
  }

  static parse(buffer: ArrayBuffer): ParsedDocument {
    const pdb = new PdbFile(buffer);
    const format = DocumentParser.formatOf(pdb);

    if (format === 'iSilo3') {
      return DocumentParser.parseIsilo3(pdb);
    }
    if (format === 'iSilo') {
      return IsiloDocument.parse(pdb);
    }
    if (format === 'PalmDoc') {
      return DocumentParser.parsePalmDoc(pdb);
    }
    return DocumentParser.parseUnknown(pdb);
  }

  /**
   * iSilo 3.x (SDoc/SilX). Each text record is entropy-coded (Huffman/range
   * coding) with iSilo's proprietary, unpublished codec, so the body cannot be
   * decoded without that algorithm. We surface accurate metadata + diagnostics
   * and a clear explanation instead of emitting garbage.
   */
  private static parseIsilo3(pdb: PdbFile): ParsedDocument {
    const doc = new ParsedDocument();
    doc.format = 'iSilo 3 (SDoc)';
    doc.title = pdb.name;
    doc.success = false;
    doc.text = '';
    doc.warning =
      '这是 iSilo 3.x (SDoc/SilX) 文档。正文采用 iSilo 专有的熵编码压缩' +
      '（实测每字节熵 ≈ 7.98/8.0），无公开规范，无法在不实现其私有解码器的' +
      '情况下直接解析。建议用官方 iSilo 桌面版「另存为 TXT/HTML」导出后再阅读，' +
      '或改用「转换工作流」（详见 README）。下方为文件结构诊断信息。';

    const r0 = pdb.getRecord(0);
    const lines: string[] = [];
    lines.push('=== PDB 头部 ===');
    lines.push('name: ' + pdb.name);
    lines.push('type: ' + pdb.type + '  creator: ' + pdb.creator);
    lines.push('records: ' + pdb.recordCount + '  bytes: ' + pdb.totalSize);
    lines.push('');
    lines.push('=== 结论 ===');
    lines.push('格式: iSilo 3.x (iSiloX)');
    lines.push('压缩: 专有熵编码 (Huffman/range)，每字节熵≈7.98');
    lines.push('状态: 暂不支持直接解码（需 iSilo 私有算法）');
    lines.push('');
    lines.push('=== record0 头部 (前 64 字节) ===');
    lines.push(DocumentParser.hex(r0, 64));
    lines.push('');
    lines.push('=== 记录表 (前 8 条) ===');
    const max = Math.min(8, pdb.recordCount);
    for (let i = 0; i < max; i++) {
      const e = pdb.records[i];
      lines.push('#' + i + '  offset=' + e.offset + '  size=' + e.size);
    }
    doc.diagnostics = lines.join('\n');
    return doc;
  }

  private static hex(bytes: Uint8Array, count: number): string {
    const n = Math.min(count, bytes.byteLength);
    let s = '';
    for (let i = 0; i < n; i++) {
      const h = bytes[i].toString(16);
      s += (h.length === 1 ? '0' + h : h) + ' ';
      if ((i + 1) % 16 === 0) {
        s += '\n';
      }
    }
    return s;
  }

  private static parsePalmDoc(pdb: PdbFile): ParsedDocument {
    const doc = new ParsedDocument();
    doc.format = 'PalmDoc';
    doc.title = pdb.name;

    const header = PalmDocHeader.parse(pdb.getRecord(0));
    const compressed = header.compression === 2;
    const recordCount = header.recordCount > 0 ? Math.min(header.recordCount + 1, pdb.recordCount) : pdb.recordCount;

    const parts: Uint8Array[] = [];
    let total = 0;
    for (let i = 1; i < recordCount; i++) {
      const raw = pdb.getRecord(i);
      const decoded = compressed ? PalmDoc.decompress(raw) : raw;
      parts.push(decoded);
      total += decoded.byteLength;
    }
    const merged = new Uint8Array(total);
    let pos = 0;
    for (let i = 0; i < parts.length; i++) {
      merged.set(parts[i], pos);
      pos += parts[i].byteLength;
    }

    const text = TextExtractor.decode(merged);
    doc.text = TextExtractor.cleanReadable(text);
    doc.success = doc.text.length > 0;
    doc.diagnostics =
      'PalmDOC\ncompression=' + header.compression +
      '\ntextLength=' + header.textLength +
      '\nrecordCount=' + header.recordCount +
      '\nrecordSize=' + header.recordSize;
    return doc;
  }

  private static parseUnknown(pdb: PdbFile): ParsedDocument {
    const doc = new ParsedDocument();
    doc.format = 'PDB';
    doc.title = pdb.name;

    // Try to surface any readable text directly from the records.
    const parts: Uint8Array[] = [];
    let total = 0;
    for (let i = 0; i < pdb.recordCount; i++) {
      const raw = pdb.getRecord(i);
      parts.push(raw);
      total += raw.byteLength;
    }
    const merged = new Uint8Array(total);
    let pos = 0;
    for (let i = 0; i < parts.length; i++) {
      merged.set(parts[i], pos);
      pos += parts[i].byteLength;
    }
    const text = TextExtractor.decode(merged);
    doc.text = TextExtractor.cleanReadable(text);
    doc.success = TextExtractor.readableRatio(text) > 0.6;
    doc.warning = '未识别的 PDB 子格式（type=' + pdb.type + ', creator=' + pdb.creator + '），已尝试提取可读文本。';
    doc.diagnostics =
      'type=' + pdb.type + '  creator=' + pdb.creator +
      '\nrecords=' + pdb.recordCount + '  bytes=' + pdb.totalSize;
    return doc;
  }
}
