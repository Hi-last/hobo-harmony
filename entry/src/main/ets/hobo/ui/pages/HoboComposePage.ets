import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboRepostRouteParam } from '../../model/HoboRouteParams';
import { HoboEmojiBar } from '../components/HoboEmojiBar';
import { HoboFont, HoboRadius, HoboSpace, HoboTopBar } from '../components/HoboCommon';

@Component
export struct HoboComposePage {
  @State content: string = '';
  @State imageUris: string[] = [];
  @State visible: string = '0';
  @State publishing: boolean = false;
  @State statusText: string = '';
  @State showEmoji: boolean = false;
  @State isRepost: boolean = false;
  @State repostAuthor: string = '';
  @State repostText: string = '';
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private repostId: string = '';
  private repostMid: string = '';
  private pathStack: NavPathStack = new NavPathStack();

  private toast(message: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private async pickImages(): Promise<void> {
    const remain: number = 9 - this.imageUris.length;
    if (remain <= 0) {
      this.toast('最多选择 9 张图片');
      return;
    }
    try {
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = remain;
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      const hostContext = this.getUIContext().getHostContext();
      let cacheDir: string = '';
      if (hostContext !== undefined) {
        const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
        cacheDir = context.cacheDir;
      }
      const next: string[] = this.imageUris.slice(0);
      for (let index = 0; index < result.photoUris.length; index++) {
        const uri: string = result.photoUris[index];
        let path: string = uri;
        if (cacheDir.length > 0) {
          const dest: string = cacheDir + '/hobo_up_' + Date.now().toString() + '_' + index.toString() + '.jpg';
          try {
            fs.copyFileSync(uri, dest);
            path = dest;
          } catch (error) {
            path = uri;
          }
        }
        next.push(path);
      }
      this.imageUris = next;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.statusText = err.message ?? '选择图片失败';
    }
  }

  private removeImage(index: number): void {
    const next: string[] = [];
    for (let i = 0; i < this.imageUris.length; i++) {
      if (i !== index) {
        next.push(this.imageUris[i]);
      }
    }
    this.imageUris = next;
  }

  private async publishRepost(): Promise<void> {
    if (this.publishing) {
      return;
    }
    this.publishing = true;
    this.statusText = '正在转发…';
    try {
      const text: string = this.content.trim();
      const ok: boolean = await HoboRepo.repost(this.repostId, this.repostMid,
        text.length > 0 ? text : '转发微博');
      if (ok) {
        this.toast('转发成功');
        this.pathStack.pop();
      } else {
        this.statusText = '转发失败，请稍后重试';
      }
    } catch (error) {
      this.statusText = HoboRepo.messageOf(error as Error);
    } finally {
      this.publishing = false;
    }
  }

  private async publish(): Promise<void> {
    if (this.isRepost) {
      await this.publishRepost();
      return;
    }
    const text: string = this.content.trim();
    if (text.length === 0 && this.imageUris.length === 0) {
      this.toast('写点什么再发吧');
      return;
    }
    if (this.publishing) {
      return;
    }
    this.publishing = true;
    this.statusText = '正在上传图片…';
    try {
      const picIds: string[] = [];
      const imageUris: string[] = this.imageUris.slice(0);
      let failedIndex: number = -1;
      for (let index = 0; index < imageUris.length; index++) {
        const picId: string = await HoboRepo.uploadImage(
          imageUris[index], 'pic.jpg', 'image/jpeg');
        if (picId.length === 0) {
          failedIndex = index;
          break;
        }
        picIds.push(picId);
      }
      if (failedIndex >= 0) {
        this.statusText = '第 ' + (failedIndex + 1).toString() + ' 张图片上传失败';
        return;
      }
      this.statusText = '正在发布…';
      const ok: boolean = await HoboRepo.publish(text, picIds, this.visible);
      if (ok) {
        this.toast('发布成功');
        this.pathStack.pop();
      } else {
        this.statusText = '发布失败，请稍后重试';
      }
    } catch (error) {
      this.statusText = HoboRepo.messageOf(error as Error);
    } finally {
      this.publishing = false;
    }
  }

  @Builder
  sendButton() {
    Row() {
      if (this.publishing) {
        LoadingProgress()
          .width(22)
          .height(22)
          .color(this.accent)
      } else {
        SymbolGlyph($r('sys.symbol.paperplane'))
          .fontSize(24)
          .fontColor([this.accent])
      }
    }
    .width(40)
    .height(40)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.publish();
    })
  }

  @Builder
  visibilityRow(main: string, sub: string, value: string, showDivider: boolean) {
    Column() {
      Row() {
        Column({ space: 3 }) {
          Text(main)
            .fontSize(HoboFont.BODY)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.hobo_text'))
            .width('100%')
            .textAlign(TextAlign.Start)
          Text(sub)
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_secondary'))
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (this.visible === value) {
          SymbolGlyph($r('sys.symbol.checkmark'))
            .fontSize(20)
            .fontColor([this.accent])
        }
      }
      .width('100%')
      .padding({ left: HoboSpace.CARD_PAD, right: HoboSpace.CARD_PAD, top: 14, bottom: 14 })

      if (showDivider) {
        Divider()
          .color($r('app.color.hobo_divider'))
          .strokeWidth(1)
          .margin({ left: HoboSpace.CARD_PAD })
      }
    }
    .width('100%')
    .onClick(() => {
      this.visible = value;
    })
  }

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: this.isRepost ? '转发微博' : '发微博',
          backAction: () => {
            this.pathStack.pop();
          },
          trailingBuilder: () => {
            this.sendButton();
          }
        })

        Scroll() {
          Column({ space: HoboSpace.CARD_GAP }) {
            if (this.isRepost) {
              Column({ space: 8 }) {
                Text('@' + (this.repostAuthor.length > 0 ? this.repostAuthor : '微博'))
                  .fontSize(HoboFont.SUBTITLE)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.accent)
                  .width('100%')
                  .textAlign(TextAlign.Start)
                Text(this.repostText.length > 0 ? this.repostText : '（无正文）')
                  .fontSize(HoboFont.SUBTITLE)
                  .fontColor($r('app.color.hobo_text_secondary'))
                  .width('100%')
                  .maxLines(4)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .textAlign(TextAlign.Start)
              }
              .width('100%')
              .padding(HoboSpace.CARD_PAD)
              .borderRadius(HoboRadius.CARD)
              .backgroundColor($r('app.color.hobo_surface'))
            }

            Column() {
              TextArea({
                placeholder: this.isRepost ? '说点什么…' : '分享新鲜事…',
                text: this.content
              })
                .width('100%')
                .height(this.isRepost ? 120 : 150)
                .fontSize(HoboFont.BODY)
                .padding({ left: 6, top: 8, right: 0, bottom: 0 })
                .backgroundColor(Color.Transparent)
                .onChange((value: string) => {
                  this.content = value;
                })

              Row({ space: 8 }) {
                if (!this.isRepost) {
                  SymbolGlyph($r('sys.symbol.picture'))
                    .fontSize(20)
                    .fontColor([$r('app.color.hobo_text_secondary')])
                    .onClick(() => {
                      this.pickImages();
                    })
                  Text(this.imageUris.length.toString() + '/9')
                    .fontSize(HoboFont.META)
                    .fontColor($r('app.color.hobo_text_secondary'))
                }
                SymbolGlyph(this.showEmoji ? $r('sys.symbol.xmark') : $r('sys.symbol.face_smiling'))
                  .fontSize(20)
                  .fontColor([$r('app.color.hobo_text_secondary')])
                  .margin({ left: this.isRepost ? 0 : 6 })
                  .onClick(() => {
                    this.showEmoji = !this.showEmoji;
                  })
                Blank()
                Text(this.content.length.toString())
                  .fontSize(HoboFont.META)
                  .fontColor($r('app.color.hobo_text_secondary'))
              }
              .width('100%')
              .margin({ top: 8 })
            }
            .width('100%')
            .padding(HoboSpace.CARD_PAD)
            .borderRadius(HoboRadius.CARD)
            .backgroundColor($r('app.color.hobo_surface'))

            if (this.showEmoji) {
              HoboEmojiBar({
                onSelect: (emoji: string) => {
                  this.content = this.content + emoji;
                }
              })
            }

            if (!this.isRepost && this.imageUris.length > 0) {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.imageUris, (uri: string, index: number) => {
                  Stack({ alignContent: Alignment.TopEnd }) {
                    Image(uri)
                      .width(88)
                      .height(88)
                      .objectFit(ImageFit.Cover)
                      .borderRadius(10)
                    Row() {
                      Text('×')
                        .fontSize(13)
                        .fontColor(Color.White)
                    }
                    .width(20)
                    .height(20)
                    .borderRadius(10)
                    .backgroundColor('#B3000000')
                    .justifyContent(FlexAlign.Center)
                    .margin({ top: 4, right: 4 })
                    .onClick(() => {
                      this.removeImage(index);
                    })
                  }
                  .margin({ right: 8, bottom: 8 })
                }, (uri: string, index: number): string => uri + index.toString())
                if (this.imageUris.length < 9) {
                  Row() {
                    SymbolGlyph($r('sys.symbol.plus'))
                      .fontSize(24)
                      .fontColor([$r('app.color.hobo_text_tertiary')])
                  }
                  .width(88)
                  .height(88)
                  .justifyContent(FlexAlign.Center)
                  .borderRadius(10)
                  .backgroundColor($r('app.color.hobo_surface'))
                  .margin({ right: 8, bottom: 8 })
                  .onClick(() => {
                    this.pickImages();
                  })
                }
              }
              .width('100%')
            }

            if (!this.isRepost) {
              Text('谁能看')
                .fontSize(HoboFont.SUBTITLE)
                .fontColor($r('app.color.hobo_text_secondary'))
                .width('100%')
                .padding({ left: 4, top: 6 })

              Column() {
                this.visibilityRow('公开', '所有人可见', '0', true)
                this.visibilityRow('好友圈', '仅互关好友可见', '1', true)
                this.visibilityRow('私密', '仅自己可见', '6', false)
              }
              .width('100%')
              .borderRadius(HoboRadius.CARD)
              .backgroundColor($r('app.color.hobo_surface'))
              .clip(true)
            }

            if (this.statusText.length > 0) {
              Text(this.statusText)
                .fontSize(HoboFont.META)
                .fontColor($r('app.color.hobo_danger'))
                .width('100%')
            }

            Text(this.isRepost ? '转发后内容会展示在关注流中。' :
              '发表即表示同意微博社区公约。图片会先上传到微博图床再随正文提交。')
              .fontSize(HoboFont.CAPTION)
              .fontColor($r('app.color.hobo_text_tertiary'))
              .width('100%')
              .padding({ left: 4, bottom: 20 })
          }
          .width('100%')
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 12, bottom: 12 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.hobo_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        const raw: HoboRepostRouteParam = context.pathInfo.param as HoboRepostRouteParam;
        if (raw instanceof HoboRepostRouteParam) {
          this.isRepost = true;
          this.repostId = raw.id;
          this.repostMid = raw.mid;
          this.repostAuthor = raw.author;
          this.repostText = raw.text;
        }
      }
    })
  }
}

@Builder
export function HoboComposeBuilder(): void {
  HoboComposePage()
}
