import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { HoboFeedPage, HoboPhotoPage, HoboStatus, HoboUser } from '../../data/HoboModels';
import { HoboArrayDataSource } from '../../data/HoboDataSource';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboStore } from '../../data/HoboStore';
import { HoboClipboard } from '../../utils/HoboClipboard';
import {
  HoboEmptyRouteParam,
  HoboImageViewerRouteParam,
  HoboLoginRouteParam,
  HoboProfileRouteParam,
  HoboRelationsRouteParam,
  HoboRepostRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboLinkOpener } from '../../utils/HoboLinkUtils';
import { HoboWaterfallCard } from '../components/HoboWaterfallCard';
import { HoboStateView } from '../components/HoboStateView';
import {
  HoboFont,
  HoboGroupCard,
  HoboPillChip,
  HoboRadius,
  HoboSectionHeader,
  HoboSettingRow,
  HoboSpace
} from '../components/HoboCommon';

const DOMAIN: number = 0x0117;
const MY_OFFSETS: Map<string, number> = new Map<string, number>();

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
  @StorageLink('hoboMyTab') currentTab: string = 'about';
  @State profile: HoboUser = new HoboUser();
  @State statuses: HoboStatus[] = [];
  @State photoUrls: string[] = [];
  @State listLoading: boolean = false;
  @State listPage: number = 1;
  @State photoLoadingMore: boolean = false;
  @State coverPath: string = '';
  @State slideX: number = 0;
  @State slideAlpha: number = 1;
  @State actionVisible: boolean = false;
  @State actionOptions: string[] = [];
  private actionStatus: HoboStatus = new HoboStatus();
  private cache: Map<string, HoboStatus[]> = new Map<string, HoboStatus[]>();
  private photoSource: HoboArrayDataSource<string> = new HoboArrayDataSource<string>();
  private photoCursor: string = '';
  private photoHasMore: boolean = true;
  private photoLoaded: boolean = false;
  private swipeAt: number = 0;
  private aboutScroller: Scroller = new Scroller();
  private listScroller: Scroller = new Scroller();
  private photoScroller: Scroller = new Scroller();
  private offsetTimer: number = -1;
  private slideTimer: number = -1;
  private loadToken: number = 0;
  private loadingMore: boolean = false;

  aboutToAppear(): void {
    this.chromeVisible = true;
    if (this.tabs().indexOf(this.currentTab) < 0) {
      this.currentTab = 'about';
    }
    this.loadProfile();
    this.loadCover();
    if (this.currentTab !== 'about') {
      this.loadTab(this.currentTab);
    }
  }

  aboutToDisappear(): void {
    this.loadToken++;
    this.listLoading = false;
    this.loadingMore = false;
    if (this.offsetTimer >= 0) {
      clearTimeout(this.offsetTimer);
      this.offsetTimer = -1;
    }
    if (this.slideTimer >= 0) {
      clearTimeout(this.slideTimer);
      this.slideTimer = -1;
    }
  }

  private activeScroller(): Scroller {
    if (this.currentTab === 'about') {
      return this.aboutScroller;
    }
    if (this.currentTab === 'photo') {
      return this.photoScroller;
    }
    return this.listScroller;
  }

  private rememberOffset(): void {
    let offset: number = 0;
    try {
      offset = this.activeScroller().currentOffset().yOffset;
    } catch (error) {
      offset = 0;
    }
    if (offset > 0) {
      MY_OFFSETS.set(this.currentTab, offset);
    } else {
      MY_OFFSETS.delete(this.currentTab);
    }
  }

  private restoreOffset(delay: number): void {
    const tab: string = this.currentTab;
    const saved: number = MY_OFFSETS.get(tab) ?? 0;
    if (saved <= 0) {
      return;
    }
    if (this.offsetTimer >= 0) {
      clearTimeout(this.offsetTimer);
    }
    this.offsetTimer = setTimeout(() => {
      this.offsetTimer = -1;
      if (this.currentTab !== tab) {
        return;
      }
      try {
        this.activeScroller().scrollTo({
          xOffset: 0,
          yOffset: saved,
          animation: { duration: 0, curve: Curve.Linear }
        });
      } catch (error) {
        hilog.warn(DOMAIN, 'HoboMyPage', 'restore offset failed');
      }
    }, delay);
  }

  private isSwiping(): boolean {
    return Date.now() - this.swipeAt < 350;
  }

  private setChrome(visible: boolean): void {
    if (this.chromeVisible === visible) {
      return;
    }
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.chromeVisible = visible;
    });
  }

  private handleScroll(scrollOffset: number, scrollState: ScrollState): void {
    if (scrollState === ScrollState.Idle) {
      return;
    }
    if (!this.autoHideBars) {
      this.setChrome(true);
      return;
    }
    if (scrollOffset > 2) {
      this.setChrome(false);
    } else if (scrollOffset < -2) {
      this.setChrome(true);
    }
  }

  private settleSlide(): void {
    this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.slideX = 0;
      this.slideAlpha = 1;
    });
  }

  private shiftTab(step: number): void {
    const list: string[] = this.tabs();
    const index: number = list.indexOf(this.currentTab);
    const next: number = index + step;
    if (index < 0 || next < 0 || next >= list.length) {
      this.settleSlide();
      return;
    }
    const target: string = list[next];
    this.getUIContext().animateTo({ duration: 150, curve: Curve.EaseIn }, () => {
      this.slideX = step > 0 ? -90 : 90;
      this.slideAlpha = 0.2;
    });
    if (this.slideTimer >= 0) {
      clearTimeout(this.slideTimer);
    }
    this.slideTimer = setTimeout(() => {
      this.slideTimer = -1;
      this.switchTab(target);
      this.slideX = step > 0 ? 90 : -90;
      this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
        this.slideX = 0;
        this.slideAlpha = 1;
      });
    }, 150);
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
    this.photoLoaded = false;
    this.photoCursor = '';
    this.photoHasMore = true;
    this.loadProfile();
    if (this.currentTab !== 'about') {
      this.loadTab(this.currentTab);
    }
    this.toast('已刷新主页');
  }

  private tabs(): string[] {
    return ['about', 'status', 'favorites', 'photo', 'featured', 'video'];
  }

  private tabLabel(tab: string): string {
    if (tab === 'status') {
      const count: number = this.profile.statusesCount > 0 ? this.profile.statusesCount : 0;
      return count > 0 ? '微博(' + count.toString() + ')' : '微博';
    }
    if (tab === 'favorites') {
      return '收藏';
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
    if (this.uid.length === 0) {
      return;
    }
    if (tab === 'about') {
      return;
    }
    if (tab === 'photo' && this.photoLoaded) {
      this.restoreOffset(150);
      return;
    }
    if (tab !== 'photo') {
      const cached: HoboStatus[] | undefined = this.cache.get(tab);
      if (cached !== undefined) {
        this.loadToken++;
        this.loadingMore = false;
        this.listLoading = false;
        this.statuses = cached;
        this.listPage = 1;
        this.restoreOffset(150);
        return;
      }
    }
    const token: number = ++this.loadToken;
    this.loadingMore = false;
    this.listLoading = true;
    this.listPage = 1;
    if (tab === 'photo') {
      if (this.currentTab === 'photo') {
        this.photoUrls = [];
        this.photoSource.setData([]);
      }
      this.photoCursor = '';
      this.photoHasMore = true;
    } else {
      this.statuses = [];
    }
    try {
      if (tab === 'favorites') {
        const page: HoboFeedPage = await HoboRepo.favoriteList(1);
        if (token !== this.loadToken || this.currentTab !== tab) {
          return;
        }
        this.statuses = page.items;
        this.cache.set(tab, page.items);
      } else if (tab === 'photo') {
        const photos: HoboPhotoPage = await HoboRepo.userPhotos(this.uid, '');
        if (token !== this.loadToken || this.currentTab !== tab) {
          return;
        }
        this.photoUrls = photos.items;
        this.photoSource.setData(photos.items);
        this.photoCursor = photos.cursor === null ? '' : photos.cursor;
        this.photoHasMore = photos.hasMore;
        this.photoLoaded = true;
      } else if (tab === 'video') {
        const page: HoboFeedPage = await HoboRepo.userVideos(this.uid, '');
        if (token !== this.loadToken || this.currentTab !== tab) {
          return;
        }
        this.statuses = page.items;
        this.cache.set(tab, page.items);
      } else if (tab === 'featured') {
        const page: HoboFeedPage = await HoboRepo.userFeatured(this.uid, '');
        if (token !== this.loadToken || this.currentTab !== tab) {
          return;
        }
        this.statuses = page.items;
        this.cache.set(tab, page.items);
      } else {
        const page: HoboFeedPage = await HoboRepo.userStatuses(this.uid, 1);
        if (token !== this.loadToken || this.currentTab !== tab) {
          return;
        }
        this.statuses = page.items;
        this.cache.set(tab, page.items);
      }
    } catch (error) {
      if (token === this.loadToken && this.currentTab === tab && tab !== 'photo') {
        this.statuses = [];
      }
    } finally {
      if (token === this.loadToken) {
        this.listLoading = false;
        this.restoreOffset(150);
      }
    }
  }

  private async loadMore(): Promise<void> {
    if (this.currentTab === 'about' || this.listLoading || this.loadingMore) {
      return;
    }
    const tab: string = this.currentTab;
    const token: number = this.loadToken;
    if (tab === 'photo') {
      if (this.photoLoadingMore || !this.photoHasMore || this.photoCursor.length === 0) {
        return;
      }
      this.photoLoadingMore = true;
      try {
        const photos: HoboPhotoPage = await HoboRepo.userPhotos(this.uid, this.photoCursor);
        if (token !== this.loadToken || this.currentTab !== 'photo') {
          return;
        }
        if (photos.items.length > 0) {
          this.photoUrls = this.photoUrls.concat(photos.items);
          this.photoSource.append(photos.items);
        }
        this.photoCursor = photos.cursor === null ? '' : photos.cursor;
        this.photoHasMore = photos.hasMore;
      } catch (error) {
        return;
      } finally {
        this.photoLoadingMore = false;
      }
      return;
    }
    this.loadingMore = true;
    try {
      const next: number = this.listPage + 1;
      const page: HoboFeedPage = tab === 'favorites'
        ? await HoboRepo.favoriteList(next)
        : tab === 'video'
        ? await HoboRepo.userVideos(this.uid, '')
        : (tab === 'featured'
          ? await HoboRepo.userFeatured(this.uid, '')
          : await HoboRepo.userStatuses(this.uid, next));
      if (token !== this.loadToken || this.currentTab !== tab) {
        return;
      }
      this.listPage = next;
      this.statuses = this.statuses.concat(page.items);
      this.cache.set(tab, this.statuses);
    } catch (error) {
      return;
    } finally {
      this.loadingMore = false;
    }
  }

  private switchTab(tab: string): void {
    if (this.currentTab === tab) {
      return;
    }
    if (this.slideTimer >= 0) {
      clearTimeout(this.slideTimer);
      this.slideTimer = -1;
      this.slideX = 0;
      this.slideAlpha = 1;
    }
    const previousTab: string = this.currentTab;
    this.rememberOffset();
    this.loadToken++;
    this.listLoading = false;
    this.loadingMore = false;
    this.photoLoadingMore = false;
    this.currentTab = tab;
    const previousGroup: string = previousTab === 'about' ? 'about' : (previousTab === 'photo' ? 'photo' : 'list');
    const nextGroup: string = tab === 'about' ? 'about' : (tab === 'photo' ? 'photo' : 'list');
    if (nextGroup === 'list' && previousGroup !== 'list') {
      this.listScroller = new Scroller();
    } else if (nextGroup === 'photo' && previousGroup !== 'photo') {
      this.photoScroller = new Scroller();
    } else if (nextGroup === 'about' && previousGroup !== 'about') {
      this.aboutScroller = new Scroller();
    }
    if (tab === 'about') {
      this.restoreOffset(150);
    } else {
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

  private openVideo(status: HoboStatus): void {
    const url: string = status.media.streamUrlHd.length > 0
      ? status.media.streamUrlHd : status.media.streamUrl;
    if (url.length === 0) {
      this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
      return;
    }
    this.openRoute('HoboVideo', new HoboVideoRouteParam(
      url, status.media.coverUrl, status.textPlain, status.media.streamUrlHd,
      status.media.streamUrl.length > 0 ? status.media.streamUrl : status.media.mp4_720p));
  }

  private openImagesOf(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.openRoute('HoboImageViewer', new HoboImageViewerRouteParam(urls, index));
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

  private isOwnStatus(status: HoboStatus): boolean {
    if (this.uid.length === 0) {
      return false;
    }
    return status.user.id === this.uid || status.user.idstr === this.uid;
  }

  private copyStatus(status: HoboStatus): void {
    HoboClipboard.copy(status.textPlain);
    this.toast('已复制微博正文');
  }

  private showStatusActions(status: HoboStatus): void {
    this.actionStatus = status;
    const options: string[] = ['复制正文', '转发微博', '查看详情'];
    if (this.isOwnStatus(status)) {
      options.push('删除这条微博');
    }
    this.actionOptions = options;
    this.actionVisible = true;
  }

  private runStatusAction(label: string): void {
    const status: HoboStatus = this.actionStatus;
    this.actionVisible = false;
    if (label === '复制正文') {
      this.copyStatus(status);
    } else if (label === '转发微博') {
      this.openRoute('HoboCompose', new HoboRepostRouteParam(
        status.id, status.mid, status.user.screenName, status.textPlain));
    } else if (label === '查看详情') {
      this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
    } else if (label === '删除这条微博') {
      this.deleteStatus(status);
    }
  }

  private removeStatusLocal(id: string): void {
    const next: HoboStatus[] = [];
    for (let index = 0; index < this.statuses.length; index++) {
      if (this.statuses[index].id !== id) {
        next.push(this.statuses[index]);
      }
    }
    this.statuses = next;
    const tab: string = this.currentTab;
    if (tab !== 'photo') {
      this.cache.set(tab, next);
    }
    if (this.profile.statusesCount > 0) {
      this.profile.statusesCount = this.profile.statusesCount - 1;
    }
  }

  private async deleteStatus(status: HoboStatus): Promise<void> {
    const mid: string = status.mid.length > 0 ? status.mid : status.id;
    try {
      const ok: boolean = await HoboRepo.deleteStatus(mid);
      if (ok) {
        this.removeStatusLocal(status.id);
        this.toast('已删除');
      } else {
        this.toast('删除失败');
      }
    } catch (error) {
      const raw: string = HoboRepo.messageOf(error as Error);
      if (HoboRepo.isAuthExpired(raw)) {
        this.toast(raw);
        await HoboRepo.logout();
        return;
      }
      this.toast(raw);
    }
  }

  @Builder
  statusDialog() {
    Column() {
      Text('微博操作')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
        .width('100%')
        .textAlign(TextAlign.Start)
        .margin({ bottom: 8 })

      Column({ space: 0 }) {
        ForEach(this.actionOptions, (label: string, index: number) => {
          Row({ space: 10 }) {
            Text(label)
              .fontSize(18)
              .fontColor(label === '删除这条微博' ? $r('app.color.hobo_danger') : $r('app.color.hobo_text'))
              .layoutWeight(1)
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .height(52)
          .onClick(() => {
            this.runStatusAction(label);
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
          this.actionVisible = false;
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
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: this.safeTop })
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
    Stack() {
      WaterFlow({ scroller: this.listScroller }) {
        ForEach(this.statuses, (status: HoboStatus) => {
          FlowItem() {
            HoboWaterfallCard({
              status: status,
              onOpenStatus: () => {
                this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.id));
              },
              onOpenUser: () => {
                return;
              },
              onOpenImage: (index: number) => {
                this.openImagesOf(status, index);
              },
              onOpenVideo: () => {
                this.openVideo(status);
              },
              onOpenLink: (url: string) => {
                HoboLinkOpener.open(this.pathStack, url);
              },
              onOpenRetweeted: () => {
                if (status.retweeted !== null) {
                  this.openRoute('HoboStatusDetail', new HoboStatusRouteParam(status.retweeted.id));
                }
              },
              onOpenRetweetedUser: () => {
                if (status.retweeted !== null && status.retweeted.user.id.length > 0) {
                  this.openRoute('HoboProfile', new HoboProfileRouteParam(status.retweeted.user.id));
                }
              },
              onOpenRetweetedImage: (index: number) => {
                if (status.retweeted !== null) {
                  this.openImagesOf(status.retweeted, index);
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
                this.openRoute('HoboCompose', new HoboRepostRouteParam(
                  status.id, status.mid, status.user.screenName, status.textPlain));
              },
              onMore: () => {
                this.showStatusActions(status);
              }
            })
          }
          .width('100%')
        }, (status: HoboStatus): string => status.id)
        if (this.loadingMore && this.statuses.length > 0) {
          FlowItem() {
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
          .width('100%')
        }
      }
      .columnsTemplate('1fr 1fr')
      .columnsGap(12)
      .rowsGap(14)
      .cachedCount(2)
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .onAppear(() => {
        this.restoreOffset(100);
      })
      .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
        this.rememberOffset();
        this.handleScroll(scrollOffset, scrollState);
      })
      .onReachEnd(() => {
        this.loadMore();
      })

      if (this.listLoading && this.statuses.length === 0) {
        Column({ space: 8 }) {
          LoadingProgress()
            .width(24)
            .height(24)
            .color($r('app.color.hobo_text_secondary'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.hobo_bg'))
        .hitTestBehavior(HitTestMode.None)
      } else if (!this.listLoading && this.statuses.length === 0) {
        Text('暂无内容')
          .fontSize(HoboFont.SUBTITLE)
          .fontColor($r('app.color.hobo_text_tertiary'))
          .width('100%')
          .height('100%')
          .textAlign(TextAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  photoGrid() {
    Grid(this.photoScroller) {
      LazyForEach(this.photoSource, (url: string, index: number) => {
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
    .height('100%')
    .cachedCount(6)
    .scrollBar(BarState.Off)
    .onAppear(() => {
      this.restoreOffset(100);
    })
    .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
      this.rememberOffset();
      this.handleScroll(scrollOffset, scrollState);
    })
    .onReachEnd(() => {
      this.loadMore();
    })
  }

  build() {
    Stack() {
      Column() {
      if (this.chromeVisible) {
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
      }

      Column() {
        if (this.currentTab === 'about') {
          Scroll(this.aboutScroller) {
            this.aboutTab()
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
          .onAppear(() => {
            this.restoreOffset(100);
          })
          .onDidScroll((xOffset: number, yOffset: number, scrollState: ScrollState) => {
            this.rememberOffset();
            this.handleScroll(yOffset, scrollState);
          })
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
        } else if (this.currentTab === 'photo') {
          Column() {
            Stack() {
              this.photoGrid()
              if (this.listLoading && this.photoUrls.length === 0) {
                Column() {
                  LoadingProgress()
                    .width(24)
                    .height(24)
                    .color($r('app.color.hobo_text_secondary'))
                }
                .width('100%')
                .height('100%')
                .justifyContent(FlexAlign.Center)
                .backgroundColor($r('app.color.hobo_bg'))
                .hitTestBehavior(HitTestMode.None)
              }
            }
            .layoutWeight(1)
            .width('100%')
            if (this.photoLoadingMore) {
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
              .height(40)
              .justifyContent(FlexAlign.Center)
            }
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
      .layoutWeight(1)
      .translate({ x: this.slideX })
      .opacity(this.slideAlpha)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 0, right: 0, top: 6 })
    .backgroundColor($r('app.color.hobo_bg'))
    .clip(true)
    .parallelGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 30 })
      .onActionStart(() => {
        this.swipeAt = Date.now();
      })
      .onActionUpdate((event: GestureEvent) => {
        this.swipeAt = Date.now();
        const raw: number = event.offsetX * 0.22;
        this.slideX = Math.max(-48, Math.min(48, raw));
      })
      .onActionEnd((event: GestureEvent) => {
        this.swipeAt = Date.now();
        if (event.offsetX <= -40) {
          this.shiftTab(1);
        } else if (event.offsetX >= 40) {
          this.shiftTab(-1);
        } else {
          this.settleSlide();
        }
      }))

      if (this.actionVisible) {
        Stack({ alignContent: Alignment.Center }) {
          this.statusDialog()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.actionVisible = false;
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
