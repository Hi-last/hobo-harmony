import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboComment, HoboCommentPage, HoboFavoriteResult, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboStore } from '../../data/HoboStore';
import { HoboClipboard } from '../../utils/HoboClipboard';
import {
  HoboEditHistoryRouteParam,
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboRepliesRouteParam,
  HoboRepostRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam
} from '../../model/HoboRouteParams';
import { HoboLinkOpener } from '../../utils/HoboLinkUtils';
import { HoboCommentCard } from '../components/HoboCommentCard';
import { HoboFont, HoboRadius, HoboSpace, HoboTopBar } from '../components/HoboCommon';
import { HoboEmojiBar } from '../components/HoboEmojiBar';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';

const DOMAIN: number = 0x0112;

@Component
export struct HoboStatusDetailPage {
  @State param: HoboStatusRouteParam = new HoboStatusRouteParam('');
  @State status: HoboStatus = new HoboStatus();
  @State cardVersion: number = 0;
  @State comments: HoboComment[] = [];
  @State sort: string = 'hot';
  @State loading: boolean = true;
  @State commentsLoading: boolean = false;
  @State errorText: string = '';
  @State commentText: string = '';
  @State sending: boolean = false;
  @State hasMore: boolean = true;
  @State expandedText: string = '';
  @State expanding: boolean = false;
  @State showEmoji: boolean = false;
  @State commentImage: string = '';
  @State actionDialogVisible: boolean = false;
  @State actionDialogOptions: string[] = [];
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageProp('hoboSafeBottom') safeBottom: number = 0;
  private cursor: string = '';
  private maxIdType: string = '0';
  private likePending: boolean = false;
  private pendingCommentLikes: Set<string> = new Set<string>();
  private pathStack: NavPathStack = new NavPathStack();

  private async load(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    try {
      const status: HoboStatus | null = await HoboRepo.detail(this.param.id);
      if (status === null) {
        this.errorText = '微博不存在或已删除';
        this.loading = false;
        return;
      }
      status.favorited = HoboRepo.isLocalFavorite(status.id) || status.favorited;
      this.expandedText = '';
      this.status = status;
      HoboStore.addBrowseHistory(status);
      await this.loadComments(true);
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.loading = false;
  }

  private async loadComments(reset: boolean): Promise<void> {
    if (this.commentsLoading) {
      return;
    }
    this.commentsLoading = true;
    if (reset) {
      this.cursor = '';
      this.maxIdType = '0';
      this.hasMore = true;
    }
    try {
      const page: HoboCommentPage = await HoboRepo.comments(
        this.status.id, this.status.mid, this.sort, this.cursor, this.maxIdType);
      if (reset) {
        this.comments = page.items;
      } else {
        this.comments = this.comments.concat(page.items);
      }
      this.cursor = page.cursor === null ? '' : page.cursor;
      this.maxIdType = page.maxIdType;
      this.hasMore = page.hasMore;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.commentsLoading = false;
  }

  private switchSort(sort: string): void {
    if (this.sort === sort) {
      return;
    }
    this.sort = sort;
    this.comments = [];
    this.loadComments(true);
  }

  private async sendComment(): Promise<void> {
    const text: string = this.commentText.trim();
    if (text.length === 0 || this.sending) {
      return;
    }
    this.sending = true;
    try {
      let picId: string = '';
      if (this.commentImage.length > 0) {
        picId = await HoboRepo.uploadImage(this.commentImage, 'comment.jpg', 'image/jpeg');
        if (picId.length === 0) {
          this.getUIContext().getPromptAction().showToast({ message: '评论图片上传失败' });
          return;
        }
      }
      const ok: boolean = await HoboRepo.createComment(this.status.id, this.status.mid, text, picId);
      if (ok) {
        this.commentText = '';
        this.commentImage = '';
        await this.loadComments(true);
      }
    } finally {
      this.sending = false;
    }
  }

  private async pickCommentImage(): Promise<void> {
    try {
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length === 0) {
        return;
      }
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        return;
      }
      const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      const dest: string = context.filesDir + '/hobo/comment_' + Date.now().toString() + '.jpg';
      fs.copyFileSync(result.photoUris[0], dest);
      this.commentImage = dest;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.getUIContext().getPromptAction().showToast({ message: err.message ?? '选择图片失败' });
    }
  }

  private async toggleLike(): Promise<void> {
    if (this.likePending) {
      return;
    }
    this.likePending = true;
    const wasLiked: boolean = this.status.liked;
    const count: number = this.status.attitudesCount;
    this.status.liked = !wasLiked;
    this.status.attitudesCount = wasLiked ? Math.max(0, count - 1) : count + 1;
    try {
      await HoboRepo.like(this.status.id, this.status.mid, wasLiked);
      this.cardVersion = this.cardVersion + 1;
    } catch (error) {
      this.status.liked = wasLiked;
      this.status.attitudesCount = count;
      this.cardVersion = this.cardVersion + 1;
      await this.reportWriteError(error as Error);
    } finally {
      this.likePending = false;
    }
  }

  private async reportWriteError(error: Error): Promise<void> {
    const raw: string = HoboRepo.messageOf(error);
    const expired: boolean = HoboRepo.isAuthExpired(raw);
    const message: string = expired ? '登录状态已失效，请重新登录' : raw;
    this.getUIContext().getPromptAction().showToast({ message: message });
    if (expired) {
      await HoboRepo.logout();
    }
  }

  private repost(): void {
    this.pathStack.pushDestinationByName('HoboCompose', new HoboRepostRouteParam(
      this.status.id, this.status.mid, this.status.user.screenName, this.status.textPlain))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open repost compose failed: %{public}s', error.message);
      });
  }

  private async toggleCommentLike(comment: HoboComment): Promise<void> {
    if (this.pendingCommentLikes.has(comment.id)) {
      return;
    }
    this.pendingCommentLikes.add(comment.id);
    const wasLiked: boolean = comment.liked;
    const count: number = comment.likeCount;
    comment.liked = !wasLiked;
    comment.likeCount = wasLiked ? Math.max(0, count - 1) : count + 1;
    this.comments = this.comments.slice(0);
    try {
      await HoboRepo.likeComment(comment.id, wasLiked);
    } catch (error) {
      comment.liked = wasLiked;
      comment.likeCount = count;
      this.comments = this.comments.slice(0);
      await this.reportWriteError(error as Error);
    } finally {
      this.pendingCommentLikes.delete(comment.id);
    }
  }

  private async expand(): Promise<void> {
    if (this.expanding || this.expandedText.length > 0) {
      return;
    }
    this.expanding = true;
    try {
      const text: string = await HoboRepo.longText(
        this.status.id.length > 0 ? this.status.id : this.status.mid);
      if (text.length > 0) {
        this.expandedText = text;
      } else {
        this.getUIContext().getPromptAction().showToast({ message: '没有拿到全文，请稍后重试' });
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({
        message: HoboRepo.messageOf(error as Error)
      });
    } finally {
      this.expanding = false;
    }
  }

  private copyStatus(): void {
    HoboClipboard.copy(this.expandedText.length > 0 ? this.expandedText : this.status.textPlain);
    this.getUIContext().getPromptAction().showToast({ message: '已复制微博正文' });
  }

  private async toggleFavorite(): Promise<void> {
    const wasFavorite: boolean = this.status.favorited;
    this.status.favorited = !wasFavorite;
    try {
      const result: HoboFavoriteResult = await HoboRepo.toggleFavorite(this.status);
      this.status.favorited = result.favorited;
      this.cardVersion = this.cardVersion + 1;
      if (result.syncError.length > 0) {
        this.getUIContext().getPromptAction().showToast({
          message: result.favorited ? '已收藏（' + result.syncError + '）' : '收藏失败：' + result.syncError
        });
        if (HoboRepo.isAuthExpired(result.syncError)) {
          await HoboRepo.logout();
        }
      }
    } catch (error) {
      this.status.favorited = wasFavorite;
      this.cardVersion = this.cardVersion + 1;
      await this.reportWriteError(error as Error);
    }
  }

  private openUser(uid: string): void {
    if (uid.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openReplies(comment: HoboComment): void {
    this.pathStack.pushDestinationByName('HoboReplies', new HoboRepliesRouteParam(
      this.status.id, this.status.mid, comment.id, comment.user.screenName,
      comment.text, comment.user.avatar))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open replies failed: %{public}s', error.message);
      });
  }

  private openImages(index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < this.status.pics.length; i++) {
      urls.push(this.status.pics[i].large.length > 0 ? this.status.pics[i].large : this.status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open image failed: %{public}s', error.message);
      });
  }

  private openCommentImages(comment: HoboComment, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < comment.pics.length; i++) {
      urls.push(comment.pics[i].large.length > 0 ? comment.pics[i].large : comment.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open comment image failed: %{public}s', error.message);
      });
  }

  private openRetweetedStatus(): void {
    const retweeted: HoboStatus | null = this.status.retweeted;
    if (retweeted === null) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(retweeted.id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open retweeted failed: %{public}s', error.message);
      });
  }

  private openRetweetedImages(index: number): void {
    const retweeted: HoboStatus | null = this.status.retweeted;
    if (retweeted === null) {
      return;
    }
    const urls: string[] = [];
    for (let i = 0; i < retweeted.pics.length; i++) {
      urls.push(retweeted.pics[i].large.length > 0 ? retweeted.pics[i].large : retweeted.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open retweeted image failed: %{public}s', error.message);
      });
  }

  private openRetweetedVideo(): void {
    const retweeted: HoboStatus | null = this.status.retweeted;
    if (retweeted === null) {
      return;
    }
    const url: string = retweeted.media.streamUrlHd.length > 0
      ? retweeted.media.streamUrlHd : retweeted.media.streamUrl;
    if (url.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboVideo', new HoboVideoRouteParam(
      url, retweeted.media.coverUrl, retweeted.textPlain, retweeted.media.streamUrlHd,
      retweeted.media.streamUrl.length > 0 ? retweeted.media.streamUrl : retweeted.media.mp4_720p))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open retweeted video failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    HoboLinkOpener.open(this.pathStack, url);
  }

  private openVideo(): void {
    const url: string = this.status.media.streamUrlHd.length > 0
      ? this.status.media.streamUrlHd : this.status.media.streamUrl;
    if (url.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboVideo', new HoboVideoRouteParam(
      url, this.status.media.coverUrl, this.status.textPlain, this.status.media.streamUrlHd, this.status.media.streamUrl.length > 0 ? this.status.media.streamUrl : this.status.media.mp4_720p))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open video failed: %{public}s', error.message);
      });
  }

  private openEditHistory(): void {
    this.pathStack.pushDestinationByName('HoboEditHistory', new HoboEditHistoryRouteParam(
      this.status.mid.length > 0 ? this.status.mid : this.status.id, this.status.textPlain))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboStatusDetailPage', 'open edit history failed: %{public}s', error.message);
      });
  }

  @Builder
  commentHeader() {
    Row({ space: 6 }) {
      Text('评论 ' + this.comments.length.toString())
        .fontSize(HoboFont.SECTION)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
      Blank()
      Text(this.sort === 'hot' ? '按热度' : '按时间')
        .fontSize(HoboFont.SUBTITLE)
        .fontColor($r('app.color.hobo_text_secondary'))
        .onClick(() => this.switchSort(this.sort === 'hot' ? 'time' : 'hot'))
      SymbolGlyph($r('sys.symbol.line_3_horizontal'))
        .fontSize(16)
        .fontColor([$r('app.color.hobo_text_secondary')])
        .onClick(() => this.switchSort(this.sort === 'hot' ? 'time' : 'hot'))
    }
    .width('100%')
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 16, bottom: 10 })
  }

  @Builder
  moreButton() {
    Row() {
      Text('…')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
    }
    .width(36)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.showMore();
    })
  }

  private showMore(): void {
    this.actionDialogOptions = [
      '转发微博',
      this.status.favorited ? '取消收藏' : '收藏',
      '复制正文',
      '编辑历史'
    ];
    this.actionDialogVisible = true;
  }

  private runAction(index: number): void {
    this.actionDialogVisible = false;
    if (index === 0) {
      this.repost();
    } else if (index === 1) {
      this.toggleFavorite();
    } else if (index === 2) {
      this.copyStatus();
    } else if (index === 3) {
      this.openEditHistory();
    }
  }

  @Builder
  actionDialog() {
    Column() {
      Text('微博')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
        .width('100%')
        .textAlign(TextAlign.Start)
        .margin({ bottom: 8 })

      Column({ space: 0 }) {
        ForEach(this.actionDialogOptions, (label: string, index: number) => {
          Row() {
            Text(label)
              .fontSize(18)
              .fontColor($r('app.color.hobo_text'))
              .layoutWeight(1)
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .height(52)
          .onClick(() => {
            this.runAction(index);
          })
        }, (label: string, index: number): string => label + index.toString())
      }
      .width('100%')

      Button('取消')
        .width('100%')
        .height(54)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .borderRadius(27)
        .backgroundColor(this.accent)
        .margin({ top: 16 })
        .onClick(() => {
          this.actionDialogVisible = false;
        })
    }
    .width('86%')
    .padding({ left: 24, right: 24, top: 24, bottom: 24 })
    .borderRadius(32)
    .backgroundColor($r('app.color.hobo_surface'))
    .shadow({ radius: 30, color: '#33000000', offsetX: 0, offsetY: 8 })
    .onClick(() => {
      return;
    })
  }

  build() {
    NavDestination() {
      Stack() {
      if (this.loading) {
        HoboStateView({ loading: true })
      } else if (this.errorText.length > 0 && this.status.id.length === 0) {
        HoboStateView({
          errorMessage: this.errorText,
          onRetry: () => this.load()
        })
      } else {
        Column() {
          HoboTopBar({
            barTitle: '微博',
            backAction: () => {
              this.pathStack.pop();
            },
            trailingBuilder: () => {
              this.moreButton();
            }
          })

          List({ space: 12 }) {
            ListItem() {
              HoboStatusCard({
                status: this.status,
                cardVersion: this.cardVersion,
                textOverride: this.expandedText,
                detailMode: true,
                onOpenStatus: () => {
                  return;
                },
                onOpenUser: () => this.openUser(this.status.user.id),
                onOpenImage: (index: number) => this.openImages(index),
                onOpenVideo: () => this.openVideo(),
                onOpenLink: (url: string) => this.openLink(url),
                onOpenRetweeted: () => this.openRetweetedStatus(),
                onOpenRetweetedUser: () => {
                  const retweeted: HoboStatus | null = this.status.retweeted;
                  if (retweeted !== null) {
                    this.openUser(retweeted.user.id);
                  }
                },
                onOpenRetweetedImage: (index: number) => this.openRetweetedImages(index),
                onOpenRetweetedVideo: () => this.openRetweetedVideo(),
                onLike: () => this.toggleLike(),
                onComment: () => {
                  return;
                },
                onRepost: () => {
                  this.repost();
                },
                onFavorite: () => {
                  this.toggleFavorite();
                },
                onExpand: () => {
                  this.expand();
                },
                onLongPress: () => {
                  this.copyStatus();
                }
              })
            }
            ListItem() {
              this.commentHeader()
            }
            ForEach(this.comments, (comment: HoboComment) => {
              ListItem() {
                HoboCommentCard({
                  comment: comment,
                  onOpenUser: () => this.openUser(comment.user.id),
                  onReply: () => {
                    this.commentText = '@' + comment.user.screenName + ' ';
                  },
                  onLike: () => {
                    this.toggleCommentLike(comment);
                  },
                  onOpen: () => {
                    this.openReplies(comment);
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
            if (this.commentsLoading) {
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
                .height(48)
                .justifyContent(FlexAlign.Center)
              }
            } else if (!this.hasMore && this.comments.length > 0) {
              ListItem() {
                Text('没有更多评论了')
                  .fontSize(11)
                  .fontColor($r('app.color.hobo_text_tertiary'))
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .height(36)
              }
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
          .scrollBar(BarState.Off)
          .onReachEnd(() => {
            if (this.hasMore && !this.commentsLoading) {
              this.loadComments(false);
            }
          })

          if (this.commentImage.length > 0) {
            Row({ space: 8 }) {
              Image(this.commentImage)
                .width(58)
                .height(58)
                .objectFit(ImageFit.Cover)
                .borderRadius(8)
              Text('× 移除')
                .fontSize(11)
                .fontColor($r('app.color.hobo_danger'))
                .onClick(() => {
                  this.commentImage = '';
                })
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 4 })
          }
          if (this.showEmoji) {
            HoboEmojiBar({
              onSelect: (emoji: string) => {
                this.commentText = this.commentText + emoji;
              }
            })
          }
          Row({ space: 10 }) {
            SymbolGlyph(this.showEmoji ? $r('sys.symbol.xmark') : $r('sys.symbol.face_smiling'))
              .fontSize(22)
              .fontColor([$r('app.color.hobo_text_secondary')])
              .onClick(() => {
                this.showEmoji = !this.showEmoji;
              })
            SymbolGlyph($r('sys.symbol.picture'))
              .fontSize(22)
              .fontColor([$r('app.color.hobo_text_secondary')])
              .onClick(() => {
                this.pickCommentImage();
              })
            TextInput({ placeholder: '写评论…', text: this.commentText })
              .layoutWeight(1)
              .height(40)
              .fontSize(HoboFont.SUBTITLE)
              .borderRadius(20)
              .padding({ left: 16, right: 16 })
              .backgroundColor($r('app.color.hobo_bg'))
              .onChange((value: string) => {
                this.commentText = value;
              })
            Stack() {
              if (this.sending) {
                LoadingProgress()
                  .width(18)
                  .height(18)
                  .color(this.accent)
              } else {
                SymbolGlyph($r('sys.symbol.paperplane'))
                  .fontSize(24)
                  .fontColor([this.accent])
              }
            }
            .width(36)
            .height(36)
            .onClick(() => {
              this.sendComment();
            })
          }
          .width('100%')
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 8, bottom: 10 + this.safeBottom })
          .backgroundColor($r('app.color.hobo_top_bar'))
        }
        .width('100%')
        .height('100%')
      }
      if (this.actionDialogVisible) {
        Stack({ alignContent: Alignment.Center }) {
          this.actionDialog()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.actionDialogVisible = false;
        })
      }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboStatusRouteParam;
        this.load();
      }
    })
  }
}

@Builder
export function HoboStatusDetailBuilder(): void {
  HoboStatusDetailPage()
}
