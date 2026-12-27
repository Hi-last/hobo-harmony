import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboFeedPage, HoboPhotoPage, HoboStatus, HoboUser } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import {
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboRelationsRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';
import { HoboTopBar } from '../components/HoboCommon';

const DOMAIN: number = 0x0113;

@Component
export struct HoboProfilePage {
  @State param: HoboProfileRouteParam = new HoboProfileRouteParam('');
  @State user: HoboUser = new HoboUser();
  @State tab: number = 0;
  @State statuses: HoboStatus[] = [];
  @State featured: HoboStatus[] = [];
  @State videos: HoboStatus[] = [];
  @State photos: string[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State loadingMore: boolean = false;
  @State hasMore: boolean = true;
  private profileTabs: number[] = [0, 1, 2, 3];
  private statusPage: number = 1;
  private featuredCursor: string = '';
  private videoCursor: string = '';
  private photoCursor: string = '';
  private statusLoaded: boolean = false;
  private featuredLoaded: boolean = false;
  private videosLoaded: boolean = false;
  private photosLoaded: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  private async load(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    try {
      const user: HoboUser | null = await HoboRepo.profile(this.param.uid);
      if (user !== null) {
        this.user = user;
      }
      await this.loadStatuses(1);
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.loading = false;
  }

  private async loadStatuses(page: number): Promise<void> {
    const result: HoboFeedPage = await HoboRepo.userStatuses(this.param.uid, page);
    if (page <= 1) {
      this.statuses = result.items;
    } else {
      this.statuses = this.statuses.concat(result.items);
    }
    this.statusPage = page;
    this.hasMore = result.hasMore;
    this.statusLoaded = true;
  }

  private async loadPhotos(reset: boolean): Promise<void> {
    const cursor: string = reset ? '' : this.photoCursor;
    const result: HoboPhotoPage = await HoboRepo.userPhotos(this.param.uid, cursor);
    if (reset) {
      this.photos = result.items;
    } else {
      this.photos = this.photos.concat(result.items);
    }
    this.photoCursor = result.cursor === null ? '' : result.cursor;
    this.hasMore = result.hasMore;
    this.photosLoaded = true;
  }

  private async loadFeatured(reset: boolean): Promise<void> {
    const cursor: string = reset ? '' : this.featuredCursor;
    const result: HoboFeedPage = await HoboRepo.userFeatured(this.param.uid, cursor);
    if (reset) {
      this.featured = result.items;
    } else {
      this.featured = this.featured.concat(result.items);
    }
    this.featuredCursor = result.cursor === null ? '' : result.cursor;
    this.hasMore = result.hasMore;
    this.featuredLoaded = true;
  }

  private async loadVideos(reset: boolean): Promise<void> {
    const cursor: string = reset ? '' : this.videoCursor;
    const result: HoboFeedPage = await HoboRepo.userVideos(this.param.uid, cursor);
    if (reset) {
      this.videos = result.items;
    } else {
      this.videos = this.videos.concat(result.items);
    }
    this.videoCursor = result.cursor === null ? '' : result.cursor;
    this.hasMore = result.hasMore;
    this.videosLoaded = true;
  }

  private async switchTab(tab: number): Promise<void> {
    if (this.tab === tab) {
      return;
    }
    this.tab = tab;
    this.errorText = '';
    if (this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    try {
      if (tab === 1 && !this.photosLoaded) {
        await this.loadPhotos(true);
      } else if (tab === 2 && !this.featuredLoaded) {
        await this.loadFeatured(true);
      } else if (tab === 3 && !this.videosLoaded) {
        await this.loadVideos(true);
      } else if (tab === 0) {
        this.hasMore = this.statusPage > 0;
      }
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loadingMore = false;
    }
  }

  private async loadMore(): Promise<void> {
    if (this.loadingMore || !this.hasMore) {
      return;
    }
    this.loadingMore = true;
    try {
      if (this.tab === 0) {
        await this.loadStatuses(this.statusPage + 1);
      } else if (this.tab === 1) {
        await this.loadPhotos(false);
      } else if (this.tab === 2) {
        await this.loadFeatured(false);
      } else {
        await this.loadVideos(false);
      }
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loadingMore = false;
    }
  }

  private tabLabel(tab: number): string {
    if (tab === 0) {
      return '微博';
    }
    if (tab === 1) {
      return '相册';
    }
    if (tab === 2) {
      return '精选';
    }
    return '视频';
  }

  private photoRows(): string[][] {
    const rows: string[][] = [];
    for (let index = 0; index < this.photos.length; index += 3) {
      const row: string[] = [];
      for (let offset = 0; offset < 3; offset++) {
        const position: number = index + offset;
        if (position < this.photos.length) {
          row.push(this.photos[position]);
        }
      }
      rows.push(row);
    }
    return rows;
  }

  private openStatus(id: string): void {
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboProfilePage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    if (uid === this.param.uid) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboProfilePage', 'open user failed: %{public}s', error.message);
      });
  }

  private openRelations(kind: string): void {
    this.pathStack.pushDestinationByName('HoboRelations', new HoboRelationsRouteParam(
      this.param.uid, kind, this.user.screenName))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboProfilePage', 'open relations failed: %{public}s', error.message);
      });
  }

  private openImageViewer(urls: string[], index: number): void {
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboProfilePage', 'open image failed: %{public}s', error.message);
      });
  }

  private openImages(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.openImageViewer(urls, index);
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
        hilog.warn(DOMAIN, 'HoboProfilePage', 'open video failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboProfilePage', 'open link failed: %{public}s', error.message);
      });
  }

  @Builder
  header() {
    Column({ space: 10 }) {
      Row({ space: 14 }) {
        HoboAvatar({ avatarUrl: this.user.avatarLarge, sizeValue: 64 })
        Column({ space: 4 }) {
          Row({ space: 6 }) {
            Text(this.user.screenName.length > 0 ? this.user.screenName : this.param.uid)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.hobo_text'))
            if (this.user.verified) {
              Text('V')
                .fontSize(9)
                .fontColor(Color.White)
                .width(14)
                .height(14)
                .textAlign(TextAlign.Center)
                .borderRadius(7)
                .backgroundColor($r('app.color.hobo_accent'))
            }
          }
          Text(this.user.description.length > 0 ? this.user.description : '这个人很懒，还没有填写简介')
            .fontSize(12)
            .fontColor($r('app.color.hobo_text_secondary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Row({ space: 12 }) {
            Text(this.user.friendsCount.toString() + ' 关注')
              .fontSize(11)
              .fontColor($r('app.color.hobo_text_secondary'))
              .onClick(() => this.openRelations('following'))
            Text(this.user.followersCount.toString() + ' 粉丝')
              .fontSize(11)
              .fontColor($r('app.color.hobo_text_secondary'))
              .onClick(() => this.openRelations('fans'))
            Text(this.user.statusesCount.toString() + ' 微博')
              .fontSize(11)
              .fontColor($r('app.color.hobo_text_secondary'))
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      Row({ space: 8 }) {
        Button(this.user.following ? '已关注' : '关注')
          .height(34)
          .fontSize(13)
          .fontColor(this.user.following ? $r('app.color.hobo_text') : Color.White)
          .backgroundColor(this.user.following ? $r('app.color.hobo_surface') : $r('app.color.hobo_accent'))
          .borderRadius(17)
          .onClick(async () => {
            try {
              const ok: boolean = await HoboRepo.follow(this.param.uid, !this.user.following);
              if (ok) {
                this.user.following = !this.user.following;
              }
            } catch (error) {
              return;
            }
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(14)
    .borderRadius(16)
    .backgroundColor($r('app.color.hobo_surface'))
  }

  @Builder
  tabBar() {
    Row({ space: 8 }) {
      ForEach(this.profileTabs, (item: number) => {
        Text(this.tabLabel(item))
          .fontSize(13)
          .fontColor(this.tab === item ? Color.White : $r('app.color.hobo_text_secondary'))
          .textAlign(TextAlign.Center)
          .height(32)
          .borderRadius(16)
          .backgroundColor(this.tab === item ? $r('app.color.hobo_accent') : $r('app.color.hobo_surface'))
          .layoutWeight(1)
          .onClick(() => this.switchTab(item))
      }, (item: number): string => item.toString())
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  photoGrid() {
    Column({ space: 4 }) {
      ForEach(this.photoRows(), (row: string[], rowIndex: number) => {
        Row({ space: 4 }) {
          ForEach(row, (url: string, index: number) => {
            Image(url)
              .width('32%')
              .aspectRatio(1)
              .objectFit(ImageFit.Cover)
              .borderRadius(8)
              .backgroundColor($r('app.color.hobo_bg_secondary'))
              .onClick(() => {
                this.openImageViewer(this.photos, this.photos.indexOf(url));
              })
          }, (url: string, index: number): string => rowIndex.toString() + '-' + index.toString())
        }
        .width('100%')
      }, (row: string[], rowIndex: number): string => rowIndex.toString())
      if (this.photos.length === 0) {
        HoboStateView({ emptyText: '还没有相册内容' })
      }
    }
    .width('100%')
  }

  @Builder
  statusCard(status: HoboStatus) {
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

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: this.user.screenName.length > 0 ? this.user.screenName : '个人主页',
          backAction: () => {
            this.pathStack.pop();
          }
        })
      if (this.loading) {
        Column() {
          HoboStateView({ loading: true })
        }
        .layoutWeight(1)
      } else if (this.errorText.length > 0 && this.statuses.length === 0) {
        Column() {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.load()
          })
        }
        .layoutWeight(1)
      } else {
        List({ space: 10 }) {
          ListItem() {
            this.header()
          }
          ListItem() {
            this.tabBar()
          }
          if (this.tab === 0) {
            ForEach(this.statuses, (status: HoboStatus) => {
              ListItem() {
                this.statusCard(status)
              }
            }, (status: HoboStatus): string => status.id)
          } else if (this.tab === 1) {
            ListItem() {
              this.photoGrid()
            }
          } else if (this.tab === 2) {
            ForEach(this.featured, (status: HoboStatus) => {
              ListItem() {
                this.statusCard(status)
              }
            }, (status: HoboStatus): string => status.id)
          } else {
            ForEach(this.videos, (status: HoboStatus) => {
              ListItem() {
                this.statusCard(status)
              }
            }, (status: HoboStatus): string => status.id)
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
              .height(48)
              .justifyContent(FlexAlign.Center)
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 14, right: 14, top: 8 })
        .scrollBar(BarState.Off)
        .onReachEnd(() => {
          this.loadMore();
        })
      }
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
        this.param = context.pathInfo.param as HoboProfileRouteParam;
        this.load();
      }
    })
  }
}

@Builder
export function HoboProfileBuilder(): void {
  HoboProfilePage()
}
