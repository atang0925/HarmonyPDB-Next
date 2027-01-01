import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { BookInfo } from '../model/BookInfo';
import { DocumentParser } from '../pdb/DocumentParser';
import { Logger } from './Logger';

const PREF_NAME = 'pdb_reader_store';
const KEY_BOOKS = 'books_json';

/**
 * FileService - import / persist / read book files.
 *
 * Imported files are copied into the app sandbox (filesDir) and their metadata
 * is persisted with @ohos.data.preferences so the bookshelf survives restarts.
 * Picking files uses DocumentViewPicker, which needs no runtime permission.
 */
export class FileService {
  private static mutationBusy: boolean = false;
  private static sequence: number = 0;

  private static ctx(context: common.UIAbilityContext): common.UIAbilityContext {
    return context;
  }

  private static async getPref(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    const options: preferences.Options = { name: PREF_NAME };
    return preferences.getPreferences(context, options);
  }

  static async listBooks(context: common.UIAbilityContext): Promise<BookInfo[]> {
    try {
      const pref = await FileService.getPref(context);
      const json = await pref.get(KEY_BOOKS, '[]') as string;
      const arr = JSON.parse(json) as BookInfo[];
      return arr;
    } catch (e) {
      Logger.error('listBooks failed: ' + JSON.stringify(e));
      return [];
    }
  }

  private static async saveBooks(context: common.UIAbilityContext, list: BookInfo[]): Promise<void> {
    const pref = await FileService.getPref(context);
    await pref.put(KEY_BOOKS, JSON.stringify(list));
    await pref.flush();
  }

  /** Open the system document picker and return the selected file URI, or null. */
  private static async pickFile(context: common.UIAbilityContext): Promise<string | null> {
    const documentPicker = new picker.DocumentViewPicker(context);
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    const uris = await documentPicker.select(options);
    if (uris && uris.length > 0) {
      return uris[0];
    }
    return null;
  }

  private static async readUriToBuffer(uri: string): Promise<ArrayBuffer> {
    const file: fs.File = await fs.open(uri, fs.OpenMode.READ_ONLY);
    try {
      const stat: fs.Stat = await fs.stat(file.fd);
      const buf: ArrayBuffer = new ArrayBuffer(stat.size);
      if (await fs.read(file.fd, buf) !== buf.byteLength) {
        throw new Error('Incomplete source read');
      }
      return buf;
    } finally {
      await fs.close(file);
    }
  }

  /** Import a file chosen by the user: copy into sandbox + record metadata. */
  static async importBook(context: common.UIAbilityContext): Promise<BookInfo | null> {
    if (FileService.mutationBusy) {
      throw new Error('Bookshelf update in progress');
    }
    FileService.mutationBusy = true;
    try {
      return await FileService.importLocked(context);
    } finally {
      FileService.mutationBusy = false;
    }
  }

  private static async importLocked(context: common.UIAbilityContext): Promise<BookInfo | null> {
    const uri = await FileService.pickFile(context);
    if (!uri) {
      return null;
    }
    const buf: ArrayBuffer = await FileService.readUriToBuffer(uri);

    const fileName = FileService.baseName(uri);
    const destPath = context.filesDir + '/' + Date.now() + '_' + (++FileService.sequence) + '_' + fileName;
    const destFile: fs.File = await fs.open(destPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      try {
        if (await fs.write(destFile.fd, buf) !== buf.byteLength) {
          throw new Error('Incomplete destination write');
        }
      } finally {
        await fs.close(destFile);
      }
    } catch (e) {
      try { await fs.unlink(destPath); } catch (cleanupError) {
        Logger.error('import cleanup failed: ' + JSON.stringify(cleanupError));
      }
      throw new Error('File copy failed: ' + JSON.stringify(e));
    }

    let format = 'PDB';
    try {
      format = DocumentParser.detectFormat(buf);
    } catch (e) {
      Logger.error('detectFormat failed: ' + JSON.stringify(e));
    }

    const info = new BookInfo();
    info.name = fileName;
    info.path = destPath;
    info.size = buf.byteLength;
    info.format = format;
    info.addedAt = Date.now();

    const list = await FileService.listBooks(context);
    list.unshift(info);
    await FileService.saveBooks(context, list);
    return info;
  }

  static async deleteBook(context: common.UIAbilityContext, book: BookInfo): Promise<void> {
    if (FileService.mutationBusy) {
      throw new Error('Bookshelf update in progress');
    }
    FileService.mutationBusy = true;
    try {
      await FileService.deleteLocked(context, book);
    } finally {
      FileService.mutationBusy = false;
    }
  }

  private static async deleteLocked(context: common.UIAbilityContext, book: BookInfo): Promise<void> {
    try {
      if (fs.accessSync(book.path)) {
        fs.unlinkSync(book.path);
      }
    } catch (e) {
      Logger.error('deleteBook unlink failed: ' + JSON.stringify(e));
    }
    const list = await FileService.listBooks(context);
    const filtered = list.filter((b: BookInfo) => b.path !== book.path);
    await FileService.saveBooks(context, filtered);
  }

  static readFile(path: string): ArrayBuffer {
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      const stat = fs.statSync(file.fd);
      const buf = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, buf);
      return buf;
    } finally {
      fs.closeSync(file);
    }
  }

  static baseName(uri: string): string {
    const idx = uri.lastIndexOf('/');
    return idx >= 0 ? uri.substring(idx + 1) : uri;
  }

  static sizeText(bytes: number): string {
    if (bytes < 1024) {
      return bytes + ' B';
    }
    if (bytes < 1024 * 1024) {
      return (bytes / 1024).toFixed(1) + ' KB';
    }
    return (bytes / (1024 * 1024)).toFixed(1) + ' MB';
  }
}
