import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BookInfo } from '../model/BookInfo';
import { BookStore } from '../model/BookStore';
import { FileService } from '../utils/FileService';
import { DocumentParser } from '../pdb/DocumentParser';
import { Logger } from '../utils/Logger';

@Entry
@Component
struct Index {
  @State books: BookInfo[] = [];
  @State loading: boolean = false;
  @State importing: boolean = false;

  private context(): common.UIAbilityContext {
    return getContext(this) as common.UIAbilityContext;
  }

  aboutToAppear(): void {
    this.refresh();
  }

  onPageShow(): void {
    this.refresh();
  }

  async refresh(): Promise<void> {
    this.books = await FileService.listBooks(this.context());
  }

  async importBook(): Promise<void> {
    if (this.importing) { return; }
    this.importing = true;
    try {
      const info = await FileService.importBook(this.context());
      if (info) {
        await this.refresh();
        promptAction.showToast({ message: '已导入：' + info.name });
      }
    } catch (e) {
      Logger.error('import failed: ' + JSON.stringify(e));
      promptAction.showToast({ message: '导入失败' });
    } finally {
      this.importing = false;
    }
  }

  async openBook(book: BookInfo): Promise<void> {
    if (this.loading) {
      return;
    }
    this.loading = true;
    try {
      const buf = FileService.readFile(book.path);
      const doc = DocumentParser.parse(buf);
      doc.title = book.name;
      BookStore.current = doc;
      router.pushUrl({ url: 'pages/ReaderPage' });
    } catch (e) {
      Logger.error('open failed: ' + JSON.stringify(e));
      promptAction.showToast({ message: '打开失败：文件可能损坏或格式不支持' });
    } finally {
      this.loading = false;
    }
  }

  async deleteBook(book: BookInfo): Promise<void> {
    if (this.importing) { return; }
    try {
      await FileService.deleteBook(this.context(), book);
      await this.refresh();
      promptAction.showToast({ message: '已删除' });
    } catch (e) {
      Logger.error('delete failed: ' + JSON.stringify(e));
      promptAction.showToast({ message: '删除失败或书架正在更新' });
    }
  }

  @Builder
  deleteButton(book: BookInfo) {
    Button('删除')
      .enabled(!this.importing)
      .type(ButtonType.Normal)
      .backgroundColor('#FF3B30')
      .fontColor(Color.White)
      .height('100%')
      .width(80)
      .onClick(() => this.deleteBook(book))
  }

  build() {
    Column() {
      // Title bar
      Row() {
        Text('PDB 阅读器')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
        Blank()
        Button(this.importing ? '导入中…' : '导入')
          .enabled(!this.importing)
          .fontSize(15)
          .height(36)
          .onClick(() => this.importBook())
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      if (this.books.length === 0) {
        Column() {
          Text('📚')
            .fontSize(48)
          Text('还没有书籍')
            .fontSize(16)
            .fontColor('#999999')
            .margin({ top: 12 })
          Text('点击右上角「导入」添加 iSilo / PDB 文件')
            .fontSize(13)
            .fontColor('#BBBBBB')
            .margin({ top: 6 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.books, (item: BookInfo) => {
            ListItem() {
              Row() {
                Column() {
                  Text(item.name)
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#1A1A1A')
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.format + ' · ' + FileService.sizeText(item.size))
                    .fontSize(12)
                    .fontColor('#999999')
                    .margin({ top: 6 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .padding(14)
            }
            .backgroundColor(Color.White)
            .borderRadius(12)
            .onClick(() => this.openBook(item))
            .swipeAction({ end: this.deleteButton(item) })
          }, (item: BookInfo) => item.path)
        }
        .layoutWeight(1)
        .padding({ left: 12, right: 12, bottom: 12 })
      }

      if (this.loading) {
        Row() {
          LoadingProgress().width(28).height(28)
          Text('正在解析…').fontSize(14).fontColor('#666666').margin({ left: 8 })
        }
        .padding(12)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F3F5')
  }
}
