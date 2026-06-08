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

    if (format === 'iSilo') {
      return IsiloDocument.parse(pdb);
    }
    if (format === 'PalmDoc') {
      return DocumentParser.parsePalmDoc(pdb);
    }
    return DocumentParser.parseUnknown(pdb);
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
