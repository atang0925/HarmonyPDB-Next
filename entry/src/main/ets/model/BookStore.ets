import { ParsedDocument } from '../pdb/DocumentModel';

/**
 * BookStore - tiny in-memory hand-off for the document currently being opened.
 * Avoids serializing a large parsed document through router params.
 */
export class BookStore {
  static current: ParsedDocument | null = null;
}
