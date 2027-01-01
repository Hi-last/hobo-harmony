import { HoboComment, HoboPic } from '../../data/HoboModels';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboAvatar } from './HoboAvatar';
import { HoboRichText } from './HoboRichText';
import { HoboFont, HoboRadius, HoboSpace } from './HoboCommon';

@Component
export struct HoboCommentCard {
  comment: HoboComment = new HoboComment();
  @StorageLink('hoboFontScale') fontScale: number = 100;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  onOpenUser: () => void = () => {
  };
  onReply: () => void = () => {
  };
  onLike: () => void = () => {
  };
  onOpen: () => void = () => {
  };
  onOpenImage: (index: number) => void = () => {
  };
  onOpenLink: (url: string) => void = () => {
  };

  private scaled(base: number): number {
    return base * this.fontScale / 100;
  }

  private metaLine(): string {
    const parts: string[] = [];
    if (this.comment.floor > 0) {
      parts.push(this.comment.floor.toString() + '楼');
    }
    const time: string = HoboFormat.relativeTime(this.comment.createdAt);
    if (time.length > 0) {
      parts.push(time);
    }
    if (this.comment.region.length > 0) {
      parts.push(this.comment.region);
    }
    return parts.join(' · ');
  }

  @Builder
  replyPreview() {
    if (this.comment.replies.length > 0) {
      Column({ space: 5 }) {
        ForEach(this.comment.replies.slice(0, 2), (reply: HoboComment) => {
          Row({ space: 0 }) {
            Text(reply.user.screenName + '：')
              .fontSize(this.scaled(HoboFont.META))
              .fontColor(this.accent)
              .maxLines(1)
            Text(reply.textPlain)
              .fontSize(this.scaled(HoboFont.META))
              .fontColor($r('app.color.hobo_text_secondary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }, (reply: HoboComment): string => reply.id)
        if (this.comment.replyCount > 0) {
          Text('查看全部 ' + this.comment.replyCount.toString() + ' 条回复')
            .fontSize(this.scaled(HoboFont.META))
            .fontColor(this.accent)
            .width('100%')
            .textAlign(TextAlign.Start)
        }
      }
      .width('100%')
      .padding(10)
      .borderRadius(HoboRadius.BLOCK)
      .backgroundColor($r('app.color.hobo_bg'))
      .onClick(() => {
        this.onOpen();
      })
    }
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        HoboAvatar({
          avatarUrl: this.comment.user.avatar,
          sizeValue: 44,
          onOpen: () => {
            this.onOpenUser();
          }
        })
        Column({ space: 3 }) {
          Row({ space: 5 }) {
            Text(this.comment.user.screenName)
              .fontSize(this.scaled(HoboFont.NAME))
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.hobo_text'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: 150 })
              .textAlign(TextAlign.Start)
            if (this.comment.user.verified) {
              Text('V')
                .fontSize(9)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .width(15)
                .height(15)
                .textAlign(TextAlign.Center)
                .borderRadius(7.5)
                .backgroundColor('#5B7CC4')
            }
          }

          Text(this.metaLine())
            .fontSize(this.scaled(HoboFont.META))
            .fontColor($r('app.color.hobo_text_secondary'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      HoboRichText({
        textHtml: this.comment.text,
        fontSizeValue: this.scaled(HoboFont.COMMENT),
        onOpenLink: (url: string) => {
          this.onOpenLink(url);
        }
      })
      if (this.comment.pics.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.comment.pics, (pic: HoboPic, idx: number) => {
            Image(pic.large.length > 0 ? pic.large : pic.url)
              .width(120)
              .height(120)
              .objectFit(ImageFit.Cover)
              .borderRadius(8)
              .margin({ right: 6, bottom: 6 })
              .onClick(() => {
                this.onOpenImage(idx);
              })
          }, (pic: HoboPic, idx: number): string => pic.url + idx.toString())
        }
        .width('100%')
        .margin({ top: 4 })
      }
      this.replyPreview()

      Row({ space: 40 }) {
        Row({ space: 7 }) {
          SymbolGlyph(this.comment.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
            .fontSize(20)
            .fontColor([this.comment.liked ? this.accent : $r('app.color.hobo_text_secondary')])
          Text(this.comment.likeCount > 0 ?
            '赞 ' + HoboFormat.compactNumber(this.comment.likeCount) : '赞')
            .fontSize(this.scaled(HoboFont.META))
            .fontColor(this.comment.liked ? this.accent : $r('app.color.hobo_text_secondary'))
        }
        .onClick(() => {
          this.onLike();
        })

        Row({ space: 7 }) {
          SymbolGlyph($r('sys.symbol.ellipsis_message'))
            .fontSize(20)
            .fontColor([$r('app.color.hobo_text_secondary')])
          Text(this.comment.replyCount > 0 ?
            '回复 ' + HoboFormat.compactNumber(this.comment.replyCount) : '回复')
            .fontSize(this.scaled(HoboFont.META))
            .fontColor($r('app.color.hobo_text_secondary'))
        }
        .onClick(() => {
          this.onOpen();
        })
      }
      .width('100%')
      .margin({ top: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
  }
}
