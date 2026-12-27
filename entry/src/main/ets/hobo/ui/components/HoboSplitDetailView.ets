import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboComment, HoboCommentPage, HoboFavoriteResult, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboClipboard } from '../../utils/HoboClipboard';
import {
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboRepliesRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboCommentCard } from '../components/HoboCommentCard';
import { HoboFont, HoboSpace } from '../components/HoboCommon';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';

const DOMAIN: number = 0x0113;

@Component
export struct HoboSplitDetailView {
  @Prop @Watch('onStatusChanged') statusId: string = '';
  pathStack: NavPathStack = new NavPathStack();
  onBack: () => void = () => {
    return;
  };
  @State status: HoboStatus = new HoboStatus();
  @State cardVersion: number = 0;
  @State comments: HoboComment[] = [];
  @State sort: string = 'hot';
  @State loading: boolean = true;
  @State commentsLoading: boolean = false;
  @State errorText: string = '';
  @State hasMore: boolean = true;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  @StorageProp('hoboSafeBottom') safeBottom: number = 0;
  private cursor: string = '';
  private maxIdType: string = '0';

  aboutToAppear(): void {
    this.load();
  }

  onStatusChanged(): void {
    this.load();
  }

  private async load(): Promise<void> {
    if (this.statusId.length === 0) {
      this.loading = false;
      return;
    }
    this.loading = true;
    this.errorText = '';
    this.status = new HoboStatus();
    this.comments = [];
    try {
      const status: HoboStatus | null = await HoboRepo.detail(this.statusId);
      if (status === null) {
        this.errorText = '微博不存在或已删除';
      } else {
        status.favorited = HoboRepo.isLocalFavorite(status.id) || status.favorited;
        this.status = status;
        this.cardVersion = this.cardVersion + 1;
        await this.loadComments(true);
      }
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
    }
  }

  private async loadComments(reset: boolean): Promise<void> {
    if (this.commentsLoading || this.status.id.length === 0) {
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

  private switchSort(): void {
    this.sort = this.sort === 'hot' ? 'time' : 'hot';
    this.comments = [];
    this.loadComments(true);
  }

  private async toggleLike(): Promise<void> {
    const wasLiked: boolean = this.status.liked;
    const count: number = this.status.attitudesCount;
    this.status.liked = !wasLiked;
    this.status.attitudesCount = wasLiked ? Math.max(0, count - 1) : count + 1;
    this.cardVersion = this.cardVersion + 1;
    try {
      await HoboRepo.like(this.status.id, this.status.mid, wasLiked);
    } catch (error) {
      this.status.liked = wasLiked;
      this.status.attitudesCount = count;
      this.cardVersion = this.cardVersion + 1;
      this.toast(HoboRepo.messageOf(error as Error));
    }
  }

  private async repost(): Promise<void> {
    try {
      const ok: boolean = await HoboRepo.repost(this.status.id, this.status.mid, '转发微博');
      if (ok) {
        this.status.repostsCount = this.status.repostsCount + 1;
        this.cardVersion = this.cardVersion + 1;
      }
      this.toast(ok ? '转发成功' : '转发失败');
    } catch (error) {
      this.toast(HoboRepo.messageOf(error as Error));
    }
  }

  private async toggleFavorite(): Promise<void> {
    const wasFavorite: boolean = this.status.favorited;
    this.status.favorited = !wasFavorite;
    this.cardVersion = this.cardVersion + 1;
    try {
      const result: HoboFavoriteResult = await HoboRepo.toggleFavorite(this.status);
      this.status.favorited = result.favorited;
      this.cardVersion = this.cardVersion + 1;
      if (result.syncError.length > 0) {
        this.toast(result.favorited ? '已收藏（' + result.syncError + '）' : '收藏失败：' + result.syncError);
      }
    } catch (error) {
      this.status.favorited = wasFavorite;
      this.cardVersion = this.cardVersion + 1;
      this.toast(HoboRepo.messageOf(error as Error));
    }
  }

  private async toggleCommentLike(comment: HoboComment): Promise<void> {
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
      this.toast(HoboRepo.messageOf(error as Error));
    }
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private copyStatus(): void {
    HoboClipboard.copy(this.status.textPlain);
    this.toast('已复制微博正文');
  }

  private openUser(uid: string): void {
    if (uid.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open user failed: %{public}s', error.message);
      });
  }

  private openReplies(comment: HoboComment): void {
    this.pathStack.pushDestinationByName('HoboReplies', new HoboRepliesRouteParam(
      this.status.id, this.status.mid, comment.id, comment.user.screenName,
      comment.text, comment.user.avatar))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open replies failed: %{public}s', error.message);
      });
  }

  private openImages(index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < this.status.pics.length; i++) {
      urls.push(this.status.pics[i].large.length > 0 ? this.status.pics[i].large : this.status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open image failed: %{public}s', error.message);
      });
  }

  private openCommentImages(comment: HoboComment, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < comment.pics.length; i++) {
      urls.push(comment.pics[i].large.length > 0 ? comment.pics[i].large : comment.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open comment image failed: %{public}s', error.message);
      });
  }

  private openRetweetedStatus(): void {
    const retweeted: HoboStatus | null = this.status.retweeted;
    if (retweeted === null) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(retweeted.id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open retweeted failed: %{public}s', error.message);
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
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open retweeted image failed: %{public}s', error.message);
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
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open retweeted video failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open link failed: %{public}s', error.message);
      });
  }

  private openVideo(): void {
    const url: string = this.status.media.streamUrlHd.length > 0
      ? this.status.media.streamUrlHd : this.status.media.streamUrl;
    if (url.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboVideo', new HoboVideoRouteParam(
      url, this.status.media.coverUrl, this.status.textPlain, this.status.media.streamUrlHd,
      this.status.media.streamUrl.length > 0 ? this.status.media.streamUrl : this.status.media.mp4_720p))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSplitDetailView', 'open video failed: %{public}s', error.message);
      });
  }

  @Builder
  leftPane() {
    Column() {
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(22)
          .fontColor([$r('app.color.hobo_text')])
          .width(32)
          .height(32)
          .onClick(() => this.onBack())
        Text('主题')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text'))
      }
      .width('100%')
      .height(52 + this.safeTop)
      .padding({ left: 12, right: 16, top: this.safeTop })
      .alignItems(VerticalAlign.Center)
      .backgroundColor($r('app.color.hobo_top_bar'))

      if (this.loading) {
        Column() {
          HoboStateView({ loading: true })
        }
        .layoutWeight(1)
      } else if (this.errorText.length > 0 && this.status.id.length === 0) {
        Column() {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.load()
          })
        }
        .layoutWeight(1)
      } else {
        Scroll() {
          Column() {
            HoboStatusCard({
              status: this.status,
              cardVersion: this.cardVersion,
              detailMode: true,
              onOpenStatus: () => {
                return;
              },
              onOpenUser: () => {
                this.openUser(this.status.user.id);
              },
              onOpenImage: (index: number) => {
                this.openImages(index);
              },
              onOpenVideo: () => {
                this.openVideo();
              },
              onOpenLink: (url: string) => {
                this.openLink(url);
              },
              onOpenRetweeted: () => {
                this.openRetweetedStatus();
              },
              onOpenRetweetedUser: () => {
                const retweeted: HoboStatus | null = this.status.retweeted;
                if (retweeted !== null) {
                  this.openUser(retweeted.user.id);
                }
              },
              onOpenRetweetedImage: (index: number) => {
                this.openRetweetedImages(index);
              },
              onOpenRetweetedVideo: () => {
                this.openRetweetedVideo();
              },
              onLike: () => {
                this.toggleLike();
              },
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
                return;
              },
              onLongPress: () => {
                this.copyStatus();
              }
            })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 24 + this.safeBottom })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }

  @Builder
  rightPane() {
    Column() {
      Row({ space: 6 }) {
        Text('回复 ' + this.comments.length.toString())
          .fontSize(HoboFont.SECTION)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text'))
        Blank()
        Text(this.sort === 'hot' ? '按热度' : '按时间')
          .fontSize(13)
          .fontColor($r('app.color.hobo_text_secondary'))
          .onClick(() => this.switchSort())
        SymbolGlyph($r('sys.symbol.line_3_horizontal'))
          .fontSize(16)
          .fontColor([$r('app.color.hobo_text_secondary')])
          .onClick(() => this.switchSort())
      }
      .width('100%')
      .height(52 + this.safeTop)
      .padding({ left: 16, right: 16, top: this.safeTop })
      .alignItems(VerticalAlign.Center)
      .backgroundColor($r('app.color.hobo_top_bar'))

      if (this.commentsLoading && this.comments.length === 0) {
        Column() {
          HoboStateView({ loading: true })
        }
        .layoutWeight(1)
      } else if (this.comments.length === 0) {
        Column() {
          HoboStateView({ emptyText: '暂无回复' })
        }
        .layoutWeight(1)
      } else {
        List({ space: 10 }) {
          ForEach(this.comments, (comment: HoboComment) => {
            ListItem() {
              HoboCommentCard({
                comment: comment,
                onOpenUser: () => {
                  this.openUser(comment.user.id);
                },
                onReply: () => {
                  return;
                },
                onLike: () => {
                  this.toggleCommentLike(comment);
                },
                onOpen: () => {
                  this.openReplies(comment);
                },
                onOpenImage: (index: number) => {
                  this.openCommentImages(comment, index);
                }
              })
            }
          }, (comment: HoboComment): string => comment.id + '|' + (comment.liked ? '1' : '0') + '|' +
            comment.likeCount)
          if (this.commentsLoading) {
            ListItem() {
              Row({ space: 8 }) {
                LoadingProgress()
                  .width(18)
                  .height(18)
                  .color($r('app.color.hobo_text_secondary'))
                Text($r('app.string.hobo_loading'))
                  .fontSize(12)
                  .fontColor($r('app.color.hobo_text_secondary'))
              }
              .width('100%')
              .height(44)
              .justifyContent(FlexAlign.Center)
            }
          } else if (!this.hasMore) {
            ListItem() {
              Text('没有更多回复了')
                .fontSize(11)
                .fontColor($r('app.color.hobo_text_tertiary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .height(36)
            }
          }
          ListItem() {
            Row()
              .width('100%')
              .height(this.safeBottom + 12)
          }
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 14, right: 14, top: 10 })
        .scrollBar(BarState.Off)
        .onReachEnd(() => {
          if (this.hasMore && !this.commentsLoading) {
            this.loadComments(false);
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }

  build() {
    Row() {
      Column() {
        this.leftPane()
      }
      .layoutWeight(1)
      .height('100%')

      Column()
        .width(1)
        .height('100%')
        .backgroundColor($r('app.color.hobo_divider'))

      Column() {
        this.rightPane()
      }
      .layoutWeight(1)
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }
}
