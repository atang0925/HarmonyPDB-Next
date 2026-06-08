/** Metadata for a book stored in the app sandbox, persisted via preferences. */
export class BookInfo {
  name: string = '';
  path: string = '';
  size: number = 0;
  format: string = '';
  addedAt: number = 0;
}
