import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboFeedPage, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import {
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboStatusRouteParam,
  HoboTopicRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';

const DOMAIN: number = 0x011a;

@Component
export struct HoboSuperTopicPage {
  @State param: HoboTopicRouteParam = new HoboTopicRouteParam('', '', '');
  @State statuses: HoboStatus[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State checkingIn: boolean = false;
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  private cursor: string = '';
  private pathStack: NavPathStack = new NavPathStack();

  private async load(reset: boolean): Promise<void> {
    if (this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    if (reset) {
      this.page = 1;
      this.cursor = '';
      this.hasMore = true;
      this.loading = true;
      this.errorText = '';
    }
    const targetPage: number = reset ? 1 : this.page + 1;
    try {
      const result: HoboFeedPage = await HoboRepo.superTopicFeed(
        this.param.containerId, this.cursor, targetPage);
      if (reset) {
        this.statuses = result.items;
      } else {
        this.statuses = this.statuses.concat(result.items);
      }
      this.cursor = result.cursor === null ? '' : result.cursor;
      this.hasMore = result.hasMore;
      this.page = targetPage;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
  }

  private async checkIn(): Promise<void> {
    if (this.checkingIn || this.param.id.length === 0) {
      return;
    }
    this.checkingIn = true;
    try {
      const ok: boolean = await HoboRepo.checkInSuperTopic(this.param.id);
      this.getUIContext().getPromptAction().showToast({
        message: ok ? '签到成功' : '签到失败'
      });
    } finally {
      this.checkingIn = false;
    }
  }

  private openStatus(id: string): void {
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSuperTopicPage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSuperTopicPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openImages(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSuperTopicPage', 'open image failed: %{public}s', error.message);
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
      url, status.media.coverUrl, status.textPlain, status.media.streamUrlHd, status.media.streamUrl.length > 0 ? status.media.streamUrl : status.media.mp4_720p))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSuperTopicPage', 'open video failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSuperTopicPage', 'open link failed: %{public}s', error.message);
      });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text(this.param.name)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Button(this.checkingIn ? '签到中…' : '签到')
            .height(34)
            .fontSize(12)
            .borderRadius(17)
            .backgroundColor($r('app.color.hobo_accent'))
            .enabled(!this.checkingIn)
            .onClick(() => this.checkIn())
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 8 })

        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.errorText.length > 0 && this.statuses.length === 0) {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.load(true)
          })
        } else {
          List({ space: 10 }) {
            ForEach(this.statuses, (status: HoboStatus) => {
              ListItem() {
                HoboStatusCard({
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
                  onComment: () => this.openStatus(status.id),
                  onRepost: () => this.openStatus(status.id),
                  onLongPress: () => this.openStatus(status.id)
                })
              }
            }, (status: HoboStatus): string => status.id)
            if (this.statuses.length === 0) {
              ListItem() {
                HoboStateView({ emptyText: '超话里还没有内容' })
              }
              .height(240)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 14, right: 14, bottom: 10 })
          .scrollBar(BarState.Off)
          .onReachEnd(() => {
            if (this.hasMore && !this.loadingMore) {
              this.load(false);
            }
          })
        }
      }
      .width('100%')
      .height('100%')
    }
    .title(this.param.name.length > 0 ? this.param.name : '超话')
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboTopicRouteParam;
        this.load(true);
      }
    })
  }
}

@Builder
export function HoboSuperTopicBuilder(): void {
  HoboSuperTopicPage()
}
