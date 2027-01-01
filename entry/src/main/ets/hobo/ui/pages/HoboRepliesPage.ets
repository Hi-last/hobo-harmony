import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboComment, HoboCommentPage } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboImageViewerRouteParam, HoboProfileRouteParam, HoboRepliesRouteParam } from '../../model/HoboRouteParams';
import { HoboLinkOpener } from '../../utils/HoboLinkUtils';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboCommentCard } from '../components/HoboCommentCard';
import { HoboEmojiBar } from '../components/HoboEmojiBar';
import { HoboRichText } from '../components/HoboRichText';
import { HoboStateView } from '../components/HoboStateView';
import { HoboFont, HoboRadius, HoboSpace } from '../components/HoboCommon';

const DOMAIN: number = 0x011b;

@Component
export struct HoboRepliesPage {
  @State param: HoboRepliesRouteParam = new HoboRepliesRouteParam('', '', '');
  @State replies: HoboComment[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State loadingMore: boolean = false;
  @State hasMore: boolean = true;
  @State inputText: string = '';
  @State sending: boolean = false;
  @State showEmoji: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private cursor: string = '';
  private maxIdType: string = '0';
  private pendingLikes: Set<string> = new Set<string>();
  private pathStack: NavPathStack = new NavPathStack();

  private async toggleLike(comment: HoboComment): Promise<void> {
    if (this.pendingLikes.has(comment.id)) {
      return;
    }
    this.pendingLikes.add(comment.id);
    const wasLiked: boolean = comment.liked;
    const count: number = comment.likeCount;
    comment.liked = !wasLiked;
    comment.likeCount = wasLiked ? Math.max(0, count - 1) : count + 1;
    this.replies = this.replies.slice(0);
    try {
      await HoboRepo.likeComment(comment.id, wasLiked);
    } catch (error) {
      comment.liked = wasLiked;
      comment.likeCount = count;
      this.replies = this.replies.slice(0);
      const raw: string = HoboRepo.messageOf(error as Error);
      const expired: boolean = HoboRepo.isAuthExpired(raw);
      this.getUIContext().getPromptAction().showToast({
        message: expired ? '登录状态已失效，请重新登录' : raw
      });
      if (expired) {
        await HoboRepo.logout();
      }
    } finally {
      this.pendingLikes.delete(comment.id);
    }
  }

  private openLink(url: string): void {
    HoboLinkOpener.open(this.pathStack, url);
  }

  private async load(reset: boolean): Promise<void> {
    if (this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    if (reset) {
      this.cursor = '';
      this.maxIdType = '0';
      this.hasMore = true;
      this.loading = true;
      this.errorText = '';
    }
    try {
      const page: HoboCommentPage = await HoboRepo.replies(this.param.cid, this.cursor, this.maxIdType);
      if (reset) {
        this.replies = page.items;
      } else {
        this.replies = this.replies.concat(page.items);
      }
      this.cursor = page.cursor === null ? '' : page.cursor;
      this.maxIdType = page.maxIdType;
      this.hasMore = page.hasMore;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
  }

  private openUser(uid: string): void {
    if (uid.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboRepliesPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openCommentImages(comment: HoboComment, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < comment.pics.length; i++) {
      urls.push(comment.pics[i].large.length > 0 ? comment.pics[i].large : comment.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboRepliesPage', 'open image failed: %{public}s', error.message);
      });
  }

  private async send(): Promise<void> {
    const text: string = this.inputText.trim();
    if (text.length === 0 || this.sending) {
      return;
    }
    this.sending = true;
    try {
      const ok: boolean = await HoboRepo.replyComment(
        this.param.statusId, this.param.mid, this.param.cid, text);
      if (ok) {
        this.inputText = '';
        await this.load(true);
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({
        message: HoboRepo.messageOf(error as Error)
      });
    } finally {
      this.sending = false;
    }
  }

  @Builder
  originComment() {
    Row({ space: 10 }) {
      HoboAvatar({
        avatarUrl: this.param.avatar,
        sizeValue: 40,
        onOpen: () => {
          return;
        }
      })
      Column({ space: 6 }) {
        Text(this.param.name.length > 0 ? this.param.name : '原评论')
          .fontSize(HoboFont.NAME)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text'))
          .width('100%')
          .textAlign(TextAlign.Start)
        HoboRichText({
          textHtml: this.param.text,
          fontSizeValue: HoboFont.COMMENT,
          onOpenLink: (url: string) => {
            this.openLink(url);
          }
        })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
    .alignItems(VerticalAlign.Top)
  }

  build() {
    NavDestination() {
      Column() {
        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.errorText.length > 0 && this.replies.length === 0) {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.load(true)
          })
        } else {
          List({ space: 12 }) {
            if (this.param.text.length > 0) {
              ListItem() {
                this.originComment()
              }
            }
            ForEach(this.replies, (comment: HoboComment) => {
              ListItem() {
                HoboCommentCard({
                  comment: comment,
                  onOpenUser: () => this.openUser(comment.user.id),
                  onReply: () => {
                    this.inputText = '@' + comment.user.screenName + ' ';
                  },
                  onLike: () => {
                    this.toggleLike(comment);
                  },
                  onOpen: () => {
                    return;
                  },
                  onOpenImage: (index: number) => {
                    this.openCommentImages(comment, index);
                  },
                  onOpenLink: (url: string) => {
                    this.openLink(url);
                  }
                })
              }
            }, (comment: HoboComment): string => comment.id + '|' + (comment.liked ? '1' : '0') + '|' + comment.likeCount)
            if (this.replies.length === 0) {
              ListItem() {
                HoboStateView({ emptyText: '还没有回复' })
              }
              .height(240)
            }
            if (this.loadingMore) {
              ListItem() {
                Row({ space: 8 }) {
                  LoadingProgress()
                    .width(20)
                    .height(20)
                    .color($r('app.color.hobo_text_secondary'))
                  Text($r('app.string.hobo_loading'))
                    .fontSize(12)
                    .fontColor($r('app.color.hobo_text_secondary'))
                }
                .width('100%')
                .height(44)
                .justifyContent(FlexAlign.Center)
              }
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 14, right: 14, top: 10, bottom: 8 })
          .scrollBar(BarState.Off)
          .onReachEnd(() => {
            if (this.hasMore && !this.loadingMore) {
              this.load(false);
            }
          })
        }

        if (this.showEmoji) {
          HoboEmojiBar({
            onSelect: (emoji: string) => {
              this.inputText = this.inputText + emoji;
            }
          })
        }
        Row({ space: 8 }) {
          SymbolGlyph(this.showEmoji ? $r('sys.symbol.xmark') : $r('sys.symbol.face_smiling'))
            .fontSize(22)
            .fontColor([$r('app.color.hobo_text_secondary')])
            .width(32)
            .height(32)
            .onClick(() => {
              this.showEmoji = !this.showEmoji;
            })
          TextInput({ placeholder: '回复…', text: this.inputText })
            .layoutWeight(1)
            .height(40)
            .fontSize(13)
            .borderRadius(20)
            .backgroundColor($r('app.color.hobo_surface'))
            .onChange((value: string) => {
              this.inputText = value;
            })
            .onSubmit(() => {
              this.send();
            })
          Button('发送')
            .height(40)
            .fontSize(13)
            .borderRadius(20)
            .backgroundColor(this.accent)
            .enabled(!this.sending)
            .onClick(() => this.send())
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 8, bottom: 10 })
      }
      .width('100%')
      .height('100%')
    }
    .title('回复')
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboRepliesRouteParam;
        this.load(true);
      }
    })
  }
}

@Builder
export function HoboRepliesBuilder(): void {
  HoboRepliesPage()
}
