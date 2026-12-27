import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboFeedPage, HoboStatus, HoboUser } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import {
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboSearchRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';
import { HoboTopBar } from '../components/HoboCommon';

const DOMAIN: number = 0x0115;

@Component
export struct HoboSearchPage {
  @State param: HoboSearchRouteParam = new HoboSearchRouteParam('');
  @State keyword: string = '';
  @State tab: number = 0;
  @State sort: number = 1;
  @State statuses: HoboStatus[] = [];
  @State users: HoboUser[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  private async search(reset: boolean): Promise<void> {
    if (this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    if (reset) {
      this.page = 1;
      this.hasMore = true;
      this.errorText = '';
      this.loading = true;
    }
    const targetPage: number = reset ? 1 : this.page + 1;
    try {
      if (this.tab === 1) {
        const users: HoboUser[] = await HoboRepo.searchUsers(this.keyword, targetPage);
        if (reset) {
          this.users = users;
        } else {
          this.users = this.users.concat(users);
        }
        this.hasMore = users.length > 0;
      } else {
        const result: HoboFeedPage = await HoboRepo.search(this.keyword, this.sort, targetPage);
        if (reset) {
          this.statuses = result.items;
        } else {
          this.statuses = this.statuses.concat(result.items);
        }
        this.hasMore = result.hasMore;
      }
      this.page = targetPage;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
  }

  private switchTab(tab: number): void {
    if (this.tab === tab) {
      return;
    }
    this.tab = tab;
    this.statuses = [];
    this.users = [];
    this.search(true);
  }

  private switchSort(sort: number): void {
    if (this.tab === 0 && this.sort === sort) {
      return;
    }
    this.tab = 0;
    this.sort = sort;
    this.statuses = [];
    this.search(true);
  }

  private openStatus(id: string): void {
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSearchPage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSearchPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openImages(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSearchPage', 'open image failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboSearchPage', 'open link failed: %{public}s', error.message);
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
        hilog.warn(DOMAIN, 'HoboSearchPage', 'open video failed: %{public}s', error.message);
      });
  }

  @Builder
  sortChip(label: string, value: number) {
    Text(label)
      .fontSize(12)
      .fontColor(this.sort === value ? $r('app.color.hobo_accent') : $r('app.color.hobo_text_secondary'))
      .onClick(() => this.switchSort(value))
  }

  @Builder
  userRow(user: HoboUser) {
    Row({ space: 10 }) {
      HoboAvatar({ avatarUrl: user.avatar, sizeValue: 44, onOpen: () => this.openUser(user.id) })
      Column({ space: 3 }) {
        Text(user.screenName)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.hobo_text'))
        Text(user.description.length > 0 ? user.description : user.followersCount.toString() + ' 粉丝')
          .fontSize(11)
          .fontColor($r('app.color.hobo_text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Text('›')
        .fontSize(18)
        .fontColor($r('app.color.hobo_text_tertiary'))
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
    .onClick(() => this.openUser(user.id))
  }

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: '搜索',
          backAction: () => {
            this.pathStack.pop();
          }
        })
        Row({ space: 8 }) {
          TextInput({ placeholder: '搜索', text: this.keyword })
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .borderRadius(19)
            .backgroundColor($r('app.color.hobo_surface'))
            .onChange((value: string) => {
              this.keyword = value;
            })
            .onSubmit(() => {
              this.search(true);
            })
          Button('搜索')
            .height(38)
            .fontSize(13)
            .borderRadius(19)
            .backgroundColor($r('app.color.hobo_accent'))
            .onClick(() => this.search(true))
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 8, bottom: 4 })

        Row({ space: 16 }) {
          Text('综合')
            .fontSize(13)
            .fontColor(this.tab === 0 && this.sort === 1 ? $r('app.color.hobo_accent') : $r('app.color.hobo_text_secondary'))
            .onClick(() => this.switchSort(1))
          this.sortChip('实时', 61)
          this.sortChip('热门', 60)
          Text('用户')
            .fontSize(13)
            .fontColor(this.tab === 1 ? $r('app.color.hobo_accent') : $r('app.color.hobo_text_secondary'))
            .onClick(() => this.switchTab(1))
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 6, bottom: 6 })

        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.errorText.length > 0) {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.search(true)
          })
        } else if (this.tab === 1) {
          List({ space: 0 }) {
            ForEach(this.users, (user: HoboUser) => {
              ListItem() {
                this.userRow(user)
              }
            }, (user: HoboUser): string => user.id)
            if (this.users.length === 0) {
              ListItem() {
                HoboStateView({ emptyText: '没有找到相关用户' })
              }
              .height(220)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 14, right: 14 })
          .onReachEnd(() => {
            if (this.hasMore && !this.loadingMore) {
              this.search(false);
            }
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
                HoboStateView({ emptyText: '没有找到相关微博' })
              }
              .height(220)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 14, right: 14 })
          .onReachEnd(() => {
            if (this.hasMore && !this.loadingMore) {
              this.search(false);
            }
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
        this.param = context.pathInfo.param as HoboSearchRouteParam;
        this.keyword = this.param.keyword;
        this.search(true);
      }
    })
  }
}

@Builder
export function HoboSearchBuilder(): void {
  HoboSearchPage()
}
