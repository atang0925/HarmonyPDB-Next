/**
 * ParsedDocument - the format-agnostic result handed to the reader UI.
 *
 * For the 1.x/2.x scope we surface readable plain text plus diagnostics. The
 * `blocks` field is reserved for future rich layout (headings, links, images)
 * once the iSilo markup is fully decoded against real samples.
 */
export class ParsedDocument {
  title: string = '';
  format: string = 'Unknown';   // 'iSilo' | 'PalmDoc' | 'PDB' | 'Unknown'
  text: string = '';            // best-effort extracted readable text
  diagnostics: string = '';     // header / record info for debugging samples
  success: boolean = false;     // true when text extraction looks meaningful
  warning: string = '';         // human-readable note when decoding is partial
}
