import { router } from '@kit.ArkUI';
import { BookStore } from '../model/BookStore';
import { ParsedDocument } from '../pdb/DocumentModel';

@Entry
@Component
struct ReaderPage {
  @State doc: ParsedDocument = BookStore.current ?? new ParsedDocument();
  @State fontSize: number = 18;
  @State night: boolean = false;
  @State showDiagnostics: boolean = false;

  private bgColor(): string {
    return this.night ? '#1C1C1E' : '#FAF8F3';
  }

  private textColor(): string {
    return this.night ? '#D0D0D0' : '#222222';
  }

  private barColor(): string {
    return this.night ? '#2C2C2E' : '#FFFFFF';
  }

  build() {
    Column() {
      // Top bar
      Row() {
        Button('返回')
          .fontSize(15)
          .backgroundColor(Color.Transparent)
          .fontColor(this.night ? '#4C9AFF' : '#007AFF')
          .onClick(() => router.back())
        Text(this.doc.title)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.textColor())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Text(this.doc.format)
          .fontSize(12)
          .fontColor('#999999')
          .width(56)
          .textAlign(TextAlign.End)
      }
      .width('100%')
      .height(48)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.barColor())

      // Warning banner when decoding is partial
      if (this.doc.warning.length > 0) {
        Text(this.doc.warning)
          .fontSize(13)
          .fontColor('#8A6D00')
          .backgroundColor('#FFF4CC')
          .width('100%')
          .padding(12)
      }

      // Content
      Scroll() {
        Column() {
          if (this.showDiagnostics) {
            Text(this.doc.diagnostics)
              .fontSize(13)
              .fontFamily('monospace')
              .fontColor(this.textColor())
              .backgroundColor(this.night ? '#000000' : '#EEEEEE')
              .width('100%')
              .padding(12)
              .margin({ bottom: 12 })
          }

          if (this.doc.text.length > 0) {
            Text(this.doc.text)
              .fontSize(this.fontSize)
              .lineHeight(this.fontSize * 1.6)
              .fontColor(this.textColor())
              .width('100%')
              .textAlign(TextAlign.Start)
          } else {
            Text('（没有可显示的正文。请展开下方「诊断」查看文件结构，或在 README 指引下提供样本以校准 iSilo 解码器。）')
              .fontSize(15)
              .fontColor('#999999')
              .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 40 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Auto)

      // Bottom toolbar
      Row() {
        Button('A-')
          .fontSize(16)
          .layoutWeight(1)
          .backgroundColor(Color.Transparent)
          .fontColor(this.textColor())
          .onClick(() => this.fontSize = Math.max(12, this.fontSize - 2))
        Button('A+')
          .fontSize(16)
          .layoutWeight(1)
          .backgroundColor(Color.Transparent)
          .fontColor(this.textColor())
          .onClick(() => this.fontSize = Math.min(34, this.fontSize + 2))
        Button(this.night ? '☀️ 日间' : '🌙 夜间')
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(Color.Transparent)
          .fontColor(this.textColor())
          .onClick(() => this.night = !this.night)
        Button(this.showDiagnostics ? '隐藏诊断' : '诊断')
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(Color.Transparent)
          .fontColor(this.textColor())
          .onClick(() => this.showDiagnostics = !this.showDiagnostics)
      }
      .width('100%')
      .height(50)
      .backgroundColor(this.barColor())
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.bgColor())
  }
}
