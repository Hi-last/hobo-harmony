import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboFavoriteResult, HoboFeedPage, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import {
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboStateView } from '../components/HoboStateView';
import { HoboWaterfallCard } from '../components/HoboWaterfallCard';
import { HoboTopBar } from '../components/HoboCommon';

const DOMAIN: number = 0x0117;

@Component
export struct HoboFavoritesPage {
  @State statuses: HoboStatus[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  private async loadOnline(reset: boolean): Promise<void> {
    if (this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    if (reset) {
      this.page = 1;
      this.hasMore = true;
      this.loading = true;
      this.errorText = '';
    }
    const targetPage: number = reset ? 1 : this.page + 1;
    try {
      const result: HoboFeedPage = await HoboRepo.favoriteList(targetPage);
      for (let index = 0; index < result.items.length; index++) {
        const item: HoboStatus = result.items[index];
        item.favorited = true;
      }
      if (reset) {
        this.statuses = result.items;
      } else {
        this.statuses = this.statuses.concat(result.items);
      }
      this.page = targetPage;
      this.hasMore = result.hasMore;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
      if (reset) {
        const local: HoboStatus[] = HoboRepo.localFavorites();
        if (local.length > 0) {
          for (let index = 0; index < local.length; index++) {
            local[index].favorited = true;
          }
          this.statuses = local;
          this.hasMore = false;
        }
      }
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
  }

  private async toggleFavorite(status: HoboStatus): Promise<void> {
    try {
      const result: HoboFavoriteResult = await HoboRepo.toggleFavorite(status);
      status.favorited = result.favorited;
      this.statuses = this.statuses.slice(0);
      if (result.syncError.length > 0 && result.syncError !== '未登录') {
        this.getUIContext().getPromptAction().showToast({ message: '同步失败：' + result.syncError });
      }
    } catch (error) {
      return;
    }
  }

  private openStatus(id: string): void {
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFavoritesPage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFavoritesPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openImages(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFavoritesPage', 'open image failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFavoritesPage', 'open link failed: %{public}s', error.message);
      });
  }

  private openVideo(status: HoboStatus): void {
    const url: string = status.media.streamUrlHd.length > 0
      ? status.media.streamUrlHd : status.media.streamUrl;
    if (url.length === 0) {
      this.openStatus(status.id);
      return;
    }
    this.pathStack.pushDestinationByName('HoboVideo', new HoboVideoRouteParam(
      url, status.media.coverUrl, status.textPlain, status.media.streamUrlHd,
      status.media.streamUrl.length > 0 ? status.media.streamUrl : status.media.mp4_720p))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFavoritesPage', 'open video failed: %{public}s', error.message);
      });
  }

  @Builder
  statusCard(status: HoboStatus) {
    HoboWaterfallCard({
      status: status,
      onOpenStatus: () => this.openStatus(status.id),
      onOpenUser: () => this.openUser(status.user.id),
      onOpenImage: (index: number) => this.openImages(status, index),
      onOpenVideo: () => this.openVideo(status),
      onOpenLink: (url: string) => this.openLink(url),
      onOpenRetweeted: () => {
        if (status.retweeted !== null) {
          this.openStatus(status.retweeted.id);
        }
      },
      onOpenRetweetedUser: () => {
        if (status.retweeted !== null) {
          this.openUser(status.retweeted.user.id);
        }
      },
      onOpenRetweetedImage: (index: number) => {
        if (status.retweeted !== null) {
          this.openImages(status.retweeted, index);
        }
      },
      onOpenRetweetedVideo: () => {
        if (status.retweeted !== null) {
          this.openVideo(status.retweeted);
        }
      },
      onLike: () => {
        return;
      },
      onRepost: () => {
        this.openStatus(status.id);
      },
      onMore: () => this.openStatus(status.id)
    })
  }

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: '我的收藏',
          backAction: () => {
            this.pathStack.pop();
          }
        })
        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.errorText.length > 0 && this.statuses.length === 0) {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.loadOnline(true)
          })
        } else {
          if (this.errorText.length > 0) {
            Text('微博收藏夹没拉到，以下为本机收藏：' + this.errorText)
              .fontSize(12)
              .fontColor($r('app.color.hobo_text_secondary'))
              .width('100%')
              .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          }
          if (this.statuses.length === 0) {
            Column() {
              HoboStateView({ emptyText: '微博收藏夹为空' })
            }
            .width('100%')
            .layoutWeight(1)
          } else {
            WaterFlow() {
              ForEach(this.statuses, (status: HoboStatus) => {
                FlowItem() {
                  this.statusCard(status)
                }
                .width('100%')
              }, (status: HoboStatus): string => status.id)
            }
            .columnsTemplate('1fr 1fr')
            .columnsGap(12)
            .rowsGap(14)
            .width('100%')
            .layoutWeight(1)
            .padding({ left: 14, right: 14 })
            .scrollBar(BarState.Off)
            .onReachEnd(() => {
              if (this.hasMore && !this.loadingMore) {
                this.loadOnline(false);
              }
            })
          }
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.loadOnline(true);
    })
  }
}

@Builder
export function HoboFavoritesBuilder(): void {
  HoboFavoritesPage()
}
