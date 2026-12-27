import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboStatus } from '../../data/HoboModels';
import { HoboStore } from '../../data/HoboStore';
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

const DOMAIN: number = 0x0119;

@Component
export struct HoboHistoryPage {
  @State items: HoboStatus[] = [];
  @State loading: boolean = true;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private pathStack: NavPathStack = new NavPathStack();

  private async load(): Promise<void> {
    this.loading = true;
    this.items = await HoboStore.getBrowseHistory();
    this.loading = false;
  }

  private async clearAll(): Promise<void> {
    await HoboStore.clearBrowseHistory();
    this.items = [];
  }

  private openStatus(id: string): void {
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openImages(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open image failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open link failed: %{public}s', error.message);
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
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open video failed: %{public}s', error.message);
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
          barTitle: '浏览历史',
          backAction: () => {
            this.pathStack.pop();
          }
        })
        Row() {
          Text(this.items.length > 0 ? '共 ' + this.items.length.toString() + ' 条' : '')
            .fontSize(13)
            .fontColor($r('app.color.hobo_text_secondary'))
            .layoutWeight(1)
          if (this.items.length > 0) {
            Text('清空')
              .fontSize(13)
              .fontColor(this.accent)
              .onClick(() => {
                this.clearAll();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 8 })

        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.items.length === 0) {
          HoboStateView({ emptyText: '还没有浏览记录' })
        } else {
          WaterFlow() {
            ForEach(this.items, (status: HoboStatus) => {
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
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.load();
    })
  }
}

@Builder
export function HoboHistoryBuilder(): void {
  HoboHistoryPage()
}
