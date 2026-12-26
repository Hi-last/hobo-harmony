import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { HoboFeedPage, HoboPhotoPage, HoboStatus, HoboUser } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboStore } from '../../data/HoboStore';
import { HoboClipboard } from '../../utils/HoboClipboard';
import {
  HoboEmptyRouteParam,
  HoboImageViewerRouteParam,
  HoboLoginRouteParam,
  HoboRelationsRouteParam,
  HoboStatusRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboStatusCard } from '../components/HoboStatusCard';
import {
  HoboFont,
  HoboGroupCard,
  HoboPillChip,
  HoboRadius,
  HoboSectionHeader,
  HoboSettingRow,
  HoboSpace
} from '../components/HoboCommon';

@Component
export struct HoboMyPage {
  pathStack: NavPathStack = new NavPathStack();
  @StorageProp('hoboName') userName: string = '';
  @StorageProp('hoboUid') uid: string = '';
  @StorageProp('hoboAvatar') avatar: string = '';
  @StorageLink('hoboGuest') guest: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageLink('hoboChromeVisible') chromeVisible: boolean = true;
  @StorageLink('hoboAutoHideBars') autoHideBars: boolean = true;
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  @State currentTab: string = 'about';
  @State profile: HoboUser = new HoboUser();
  @State statuses: HoboStatus[] = [];
  @State photoUrls: string[] = [];
  @State listLoading: boolean = false;
  @State listPage: number = 1;
  @State coverPath: string = '';
  private cache: Map<string, HoboStatus[]> = new Map<string, HoboStatus[]>();
  private swipeAt: number = 0;

  aboutToAppear(): void {
    this.chromeVisible = true;
    this.loadProfile();
    this.loadCover();
  }

  private isSwiping(): boolean {
    return Date.now() - this.swipeAt < 350;
  }

  private handleScroll(scrollOffset: number, scrollState: ScrollState): void {
    if (scrollState === ScrollState.Idle) {
      return;
    }
    if (!this.autoHideBars) {
      if (!this.chromeVisible) {
        this.chromeVisible = true;
      }
      return;
    }
    if (scrollOffset > 2) {
      if (this.chromeVisible) {
        this.chromeVisible = false;
      }
    } else if (scrollOffset < -2) {
      if (!this.chromeVisible) {
        this.chromeVisible = true;
      }
    }
  }

  private shiftTab(step: number): void {
    const list: string[] = this.tabs();
    const index: number = list.indexOf(this.currentTab);
    const next: number = index + step;
    if (index >= 0 && next >= 0 && next < list.length) {
      this.switchTab(list[next]);
    }
  }

  private async loadCover(): Promise<void> {
    this.coverPath = await HoboStore.loadMyCover();
  }

  private async pickCover(): Promise<void> {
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
      const dest: string = context.filesDir + '/hobo_cover_' + Date.now().toString() + '.jpg';
      fs.copyFileSync(result.photoUris[0], dest);
      await HoboStore.saveMyCover(dest);
      this.coverPath = dest;
      this.toast('已设置个人页头图');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.toast(err.message ?? '设置头图失败');
    }
  }

  private menuItems(): MenuElement[] {
    const items: MenuElement[] = [
      {
        value: '设置个人页头图',
        action: () => {
          this.pickCover();
        }
      },
      {
        value: '复制主页链接',
        action: () => {
          this.copyHomeLink();
        }
      },
      {
        value: '刷新主页',
        action: () => {
          this.refreshAll();
        }
      }
    ];
    return items;
  }

  private refreshAll(): void {
    this.profile = new HoboUser();
    this.cache.clear();
    this.loadProfile();
    if (this.currentTab !== 'about') {
      this.loadTab(this.currentTab);
    }
    this.toast('已刷新主页');
  }

  private tabs(): string[] {
    return ['about', 'status', 'photo', 'featured', 'video'];
  }

  private tabLabel(tab: string): string {
    if (tab === 'status') {
      const count: number = this.profile.statusesCount > 0 ? this.profile.statusesCount : 0;
      return count > 0 ? '微博(' + count.toString() + ')' : '微博';
    }
    if (tab === 'photo') {
      return '相册';
    }
    if (tab === 'featured') {
      return '精选';
    }
    if (tab === 'video') {
      return '视频';
    }
    return '关于';
  }

  private async loadProfile(): Promise<void> {
    if (this.uid.length === 0) {
      return;
    }
    try {
      const user: HoboUser | null = await HoboRepo.profile(this.uid);
      if (user !== null) {
        this.profile = user;
      }
    } catch (error) {
      return;
    }
  }

  private async loadTab(tab: string): Promise<void> {
    if (this.uid.length === 0 || this.listLoading) {
      return;
    }
    const cached: HoboStatus[] | undefined = this.cache.get(tab);
    if (cached !== undefined) {
      this.statuses = cached;
      return;
    }
    this.listLoading = true;
    this.listPage = 1;
    this.statuses = [];
    this.photoUrls = [];
    try {
      if (tab === 'photo') {
        const photos: HoboPhotoPage = await HoboRepo.userPhotos(this.uid, '');
        this.photoUrls = photos.items;
      } else if (tab === 'video') {
        const page: HoboFeedPage = await HoboRepo.userVideos(this.uid, '');
        this.statuses = page.items;
      } else if (tab === 'featured') {
        const page: HoboFeedPage = await HoboRepo.userFeatured(this.uid, '');
        this.statuses = page.items;
      } else {
        const page: HoboFeedPage = await HoboRepo.userStatuses(this.uid, 1);
        this.statuses = page.items;
      }
      this.cache.set(tab, this.statuses);
    } catch (error) {
      this.statuses = [];
    }
    this.listLoading = false;
  }

  private async loadMore(): Promise<void> {
    if (this.currentTab === 'about' || this.currentTab === 'photo' || this.listLoading) {
      return;
    }
    this.listLoading = true;
    try {
      const next: number = this.listPage + 1;
      const page: HoboFeedPage = this.currentTab === 'video'
        ? await HoboRepo.userVideos(this.uid, '')
        : (this.currentTab === 'featured'
          ? await HoboRepo.userFeatured(this.uid, '')
          : await HoboRepo.userStatuses(this.uid, next));
      this.listPage = next;
      this.statuses = this.statuses.concat(page.items);
    } catch (error) {
      return;
    }
    this.listLoading = false;
  }

  private switchTab(tab: string): void {
    if (this.currentTab === tab) {
      return;
    }
    this.currentTab = tab;
    if (tab !== 'about') {
      this.loadTab(tab);
    }
  }

  private openRoute(name: string, param: Object): void {
    if (this.isSwiping()) {
      return;
    }
    this.pathStack.pushDestinationByName(name, param)
      .catch((error: BusinessError) => {
        this.toast(error.message);
      });
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private async logout(): Promise<void> {
    await HoboRepo.logout();
    this.pathStack.clear();
  }

  private copyHomeLink(): void {
    HoboClipboard.copy('https://m.weibo.cn/u/' + this.uid);
    this.toast('已复制主页链接');
  }

  private openHomeInBrowser(): void {
    this.openRoute('HoboWebPage', new HoboWebRouteParam('https://m.weibo.cn/u/' + this.uid, '我的主页'));
  }

  @Builder
  tabBar() {
    Row({ space: 4 }) {
      ForEach(this.tabs(), (tab: string) => {
        HoboPillChip({
          chipLabel: this.tabLabel(tab),
          isActive: this.currentTab === tab,
          chipHeight: 34,
          chipPadding: 12,
          keepSurface: true,
          onChipTap: () => {
            this.switchTab(tab);
          }
        })
      }, (tab: string): string => tab + '|' + this.tabLabel(tab) + (this.currentTab === tab ? '1' : '0'))
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceBetween)
    .padding(5)
    .borderRadius(34)
    .backgroundColor($r('app.color.hobo_surface'))
  }

  @Builder
  topBar() {
    Row({ space: 10 }) {
      if (this.avatar.length > 0) {
        Image(this.avatar)
          .width(40)
          .height(40)
          .borderRadius(20)
          .objectFit(ImageFit.Cover)
          .backgroundColor($r('app.color.hobo_bg_secondary'))
      } else {
        Text('H')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .borderRadius(20)
          .backgroundColor(this.accent)
      }
      Row({ space: 6 }) {
        Text(this.guest ? '访客模式' : (this.userName.length > 0 ? this.userName : '微博账号'))
          .fontSize(HoboFont.NAME)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.profile.gender.length > 0) {
          Text(this.profile.gender === 'f' ? '♀' : '♂')
            .fontSize(12)
            .fontColor(this.accent)
            .width(20)
            .height(20)
            .textAlign(TextAlign.Center)
            .borderRadius(10)
            .backgroundColor('#1F' + this.accent.substring(1))
        }
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Start)
      SymbolGlyph($r('sys.symbol.ellipsis_circle'))
        .fontSize(22)
        .fontColor([$r('app.color.hobo_text')])
        .width(34)
        .height(34)
        .bindMenu(this.menuItems())
      SymbolGlyph($r('sys.symbol.wrench_and_screwdriver'))
        .fontSize(22)
        .fontColor([$r('app.color.hobo_text')])
        .width(34)
        .height(34)
        .onClick(() => {
          this.openRoute('HoboSettings', new HoboEmptyRouteParam());
        })
    }
    .width('100%')
    .height(60 + this.safeTop)
    .padding({ top: this.safeTop })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  statRowInline() {
    Column() {
      Row() {
        Text('微博')
          .fontSize(HoboFont.BODY)
          .fontColor($r('app.color.hobo_text'))
        Blank()
        Text(this.profile.statusesCount.toString())
          .fontSize(HoboFont.SUBTITLE)
          .fontColor($r('app.color.hobo_text_secondary'))
      }
      .width('100%')
      .height(50)
      .padding({ left: HoboSpace.CARD_PAD, right: HoboSpace.CARD_PAD })

      Divider()
        .color($r('app.color.hobo_divider'))
        .strokeWidth(1)
        .margin({ left: HoboSpace.CARD_PAD })
    }
    .width('100%')
  }

  @Builder
  aboutTab() {
    Column({ space: HoboSpace.CARD_GAP }) {
      Row({ space: 14 }) {
        if (this.avatar.length > 0) {
          Image(this.avatar)
            .width(80)
            .height(80)
            .borderRadius(40)
            .objectFit(ImageFit.Cover)
            .backgroundColor($r('app.color.hobo_bg_secondary'))
        } else {
          Text('H')
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .width(80)
            .height(80)
            .textAlign(TextAlign.Center)
            .borderRadius(40)
            .backgroundColor(this.accent)
        }
        Column({ space: 6 }) {
          Text(this.guest ? '访客模式' : (this.userName.length > 0 ? this.userName : '微博账号'))
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.uid.length > 0 ? 'UID ' + this.uid : 'Hobo')
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_secondary'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding(HoboSpace.CARD_PAD)
      .borderRadius(HoboRadius.CARD)
      .backgroundColor($r('app.color.hobo_surface'))

      Column() {
        HoboSectionHeader({ sectionText: '数据' })
        HoboGroupCard() {
          this.statRowInline()

          Column() {
            Row() {
              Text('关注')
                .fontSize(HoboFont.BODY)
                .fontColor($r('app.color.hobo_text'))
              Blank()
              Text(this.profile.friendsCount.toString())
                .fontSize(HoboFont.SUBTITLE)
                .fontColor($r('app.color.hobo_text_secondary'))
              SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(16)
                .fontColor([$r('app.color.hobo_text_tertiary')])
                .margin({ left: 4 })
            }
            .width('100%')
            .height(50)
            .padding({ left: HoboSpace.CARD_PAD, right: HoboSpace.CARD_PAD })
            .onClick(() => {
              this.openRoute('HoboRelations', new HoboRelationsRouteParam(this.uid, 'following',
                this.userName));
            })
            Divider()
              .color($r('app.color.hobo_divider'))
              .strokeWidth(1)
              .margin({ left: HoboSpace.CARD_PAD })
          }
          .width('100%')

          Row() {
            Text('粉丝')
              .fontSize(HoboFont.BODY)
              .fontColor($r('app.color.hobo_text'))
            Blank()
            Text(this.profile.followersCount.toString())
              .fontSize(HoboFont.SUBTITLE)
              .fontColor($r('app.color.hobo_text_secondary'))
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.hobo_text_tertiary')])
              .margin({ left: 4 })
          }
          .width('100%')
          .height(50)
          .padding({ left: HoboSpace.CARD_PAD, right: HoboSpace.CARD_PAD })
          .onClick(() => {
            this.openRoute('HoboRelations', new HoboRelationsRouteParam(this.uid, 'followers',
              this.userName));
          })
        }

      }
      .width('100%')

      if (this.guest) {
        Row() {
          Text('去登录')
            .fontSize(HoboFont.BODY)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .width('100%')
        .height(44)
        .justifyContent(FlexAlign.Center)
        .borderRadius(22)
        .backgroundColor(this.accent)
        .onClick(() => {
          this.openRoute('HoboLogin', new HoboLoginRouteParam(false));
        })
      } else {
        Row() {
          SymbolGlyph($r('sys.symbol.rectangle_and_arrowshape_turn_up_right'))
            .fontSize(20)
            .fontColor([$r('app.color.hobo_danger')])
            .margin({ right: 6 })
          Text($r('app.string.hobo_logout'))
            .fontSize(HoboFont.BODY)
            .fontColor($r('app.color.hobo_danger'))
        }
        .width('100%')
        .height(52)
        .justifyContent(FlexAlign.Center)
        .borderRadius(HoboRadius.CARD)
        .backgroundColor($r('app.color.hobo_surface'))
        .onClick(() => {
          this.logout();
        })
      }
    }
    .width('100%')
  }

  @Builder
  statusList() {
    List({ space: HoboSpace.CARD_GAP }) {
      ForEach(this.statuses, (status: HoboStatus) => {
        ListItem() {
          HoboStatusCard({
            status: status,
            onOpenStatus: () => {
              this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
            },
            onOpenUser: () => {
              return;
            },
            onOpenImage: (index: number) => {
              const urls: string[] = [];
              for (let i = 0; i < status.pics.length; i++) {
                urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
              }
              this.openRoute('HoboImageViewer', new HoboImageViewerRouteParam(urls, index));
            },
            onOpenVideo: () => {
              this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
            },
            onOpenLink: (url: string) => {
              this.openRoute('HoboWebPage', new HoboWebRouteParam(url, '网页'));
            },
            onLike: () => {
              return;
            },
            onComment: () => {
              this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
            },
            onRepost: () => {
              this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
            }
          })
        }
      }, (status: HoboStatus): string => status.id)

      if (this.listLoading) {
        ListItem() {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color($r('app.color.hobo_text_secondary'))
            Text($r('app.string.hobo_loading'))
              .fontSize(HoboFont.META)
              .fontColor($r('app.color.hobo_text_secondary'))
          }
          .width('100%')
          .height(44)
          .justifyContent(FlexAlign.Center)
        }
      } else if (this.statuses.length === 0) {
        ListItem() {
          Text('暂无内容')
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_tertiary'))
            .width('100%')
            .height(120)
            .textAlign(TextAlign.Center)
        }
      }
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
      this.handleScroll(scrollOffset, scrollState);
    })
    .onReachEnd(() => {
      this.loadMore();
    })
  }

  @Builder
  photoGrid() {
    Grid() {
      ForEach(this.photoUrls, (url: string, index: number) => {
        GridItem() {
          Image(url)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Cover)
            .borderRadius(8)
            .backgroundColor($r('app.color.hobo_bg'))
        }
        .onClick(() => {
          this.openRoute('HoboImageViewer', new HoboImageViewerRouteParam(this.photoUrls, index));
        })
      }, (url: string, index: number): string => url + index.toString())
    }
    .columnsTemplate('1fr 1fr 1fr')
    .columnsGap(4)
    .rowsGap(4)
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
      this.handleScroll(scrollOffset, scrollState);
    })
  }

  build() {
    Column() {
      if (this.coverPath.length > 0) {
        Image(this.coverPath)
          .width('100%')
          .height(140)
          .objectFit(ImageFit.Cover)
          .borderRadius(HoboRadius.CARD)
          .backgroundColor($r('app.color.hobo_bg_secondary'))
          .margin({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, bottom: 6 })
      }
      this.topBar()

      Column() {
        this.tabBar()
      }
      .width('100%')
      .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 4, bottom: 8 })

      if (this.currentTab === 'about') {
        Scroll() {
          this.aboutTab()
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
        .onDidScroll((xOffset: number, yOffset: number, scrollState: ScrollState) => {
          this.handleScroll(yOffset, scrollState);
        })
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
      } else if (this.currentTab === 'photo') {
        Row() {
          this.photoGrid()
        }
        .layoutWeight(1)
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
      } else {
        Row() {
          this.statusList()
        }
        .layoutWeight(1)
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 0, right: 0, top: 6 })
    .backgroundColor($r('app.color.hobo_bg'))
    .parallelGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 30 })
      .onActionStart(() => {
        this.swipeAt = Date.now();
      })
      .onActionUpdate(() => {
        this.swipeAt = Date.now();
      })
      .onActionEnd((event: GestureEvent) => {
        this.swipeAt = Date.now();
        if (event.offsetX <= -40) {
          this.shiftTab(1);
        } else if (event.offsetX >= 40) {
          this.shiftTab(-1);
        }
      }))
  }
}
