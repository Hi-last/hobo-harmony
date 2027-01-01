import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboFeedController } from '../../data/HoboFeedController';
import { HoboFavoriteResult, HoboGroup, HoboPic, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboSession } from '../../data/HoboSession';
import { HoboSettings } from '../../data/HoboSettings';
import { HoboClipboard } from '../../utils/HoboClipboard';
import {
  HoboEditHistoryRouteParam,
  HoboEmptyRouteParam,
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboRepostRouteParam,
  HoboStatusRouteParam,
  HoboVideoRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboLinkOpener } from '../../utils/HoboLinkUtils';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboPillChip } from '../components/HoboCommon';
import { HoboRichText } from '../components/HoboRichText';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';

const DOMAIN: number = 0x0111;
const FEED_OFFSETS: Map<string, number> = new Map<string, number>();

@Component
export struct HoboFeedPage {
  pathStack: NavPathStack = new NavPathStack();
  useSplitDetail: boolean = false;
  onSelectStatus: (id: string) => void = () => {
    return;
  };
  @StorageLink('hoboGuest') guest: boolean = false;
  @StorageLink('hoboNearbyVersion') @Watch('onNearbyChanged') nearbyVersion: number = 0;
  @StorageLink('hoboFeedRefreshVersion') @Watch('onFeedRefreshRequested') feedRefreshVersion: number = 0;
  @StorageLink('hoboVisibleTabsVersion') @Watch('onVisibleTabsChanged') visibleTabsVersion: number = 0;
  @StorageLink('hoboChromeVisible') chromeVisible: boolean = true;
  @StorageLink('hoboAutoHideBars') autoHideBars: boolean = true;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  @StorageProp('hoboSafeBottom') safeBottom: number = 0;
  @StorageLink('hoboWaterfallMode') waterfallMode: boolean = false;
  @StorageProp('hoboWindowWidth') @Watch('onWindowWidthChanged') windowWidth: number = 360;
  @StorageLink('hoboFeedTab') currentTab: string = 'follow';
  @State tabs: string[] = ['follow', 'recommend', 'circle', 'special', 'favorites', 'nearby'];
  @State refreshing: boolean = false;
  @State loading: boolean = false;
  @State errorText: string = '';
  @State hasMore: boolean = true;
  @State itemCount: number = 0;
  @State groups: HoboGroup[] = [];
  @State slideX: number = 0;
  @State slideAlpha: number = 1;
  private controllers: Map<string, HoboFeedController> = new Map<string, HoboFeedController>();
  private pendingLikes: Set<string> = new Set<string>();
  private feedScroller: Scroller = new Scroller();
  private swipeAt: number = 0;
  private offsetTimer: number = -1;
  private slideTimer: number = -1;

  private offsetKey(): string {
    return this.currentTab + '|' + (this.waterfallMode ? 'w' : 'l');
  }

  private rememberOffset(): void {
    const offset: number = this.feedScroller.currentOffset().yOffset;
    if (offset > 0) {
      FEED_OFFSETS.set(this.offsetKey(), offset);
    } else {
      FEED_OFFSETS.delete(this.offsetKey());
    }
  }

  private restoreOffset(delay: number): void {
    const saved: number = FEED_OFFSETS.get(this.offsetKey()) ?? 0;
    if (saved <= 0) {
      return;
    }
    if (this.offsetTimer >= 0) {
      clearTimeout(this.offsetTimer);
    }
    this.offsetTimer = setTimeout(() => {
      this.offsetTimer = -1;
      this.feedScroller.scrollTo({
        xOffset: 0,
        yOffset: saved,
        animation: { duration: 0, curve: Curve.Linear }
      });
    }, delay);
  }

  onWindowWidthChanged(): void {
    this.restoreOffset(150);
  }

  private allTabKeys(): string[] {
    return ['follow', 'recommend', 'circle', 'special', 'favorites', 'nearby'];
  }

  private loadVisibleTabs(): void {
    const settings: HoboSettings = HoboSettings.load();
    const valid: string[] = this.allTabKeys();
    const result: string[] = [];
    for (let i = 0; i < settings.visibleTabs.length; i++) {
      const key: string = settings.visibleTabs[i];
      if (valid.indexOf(key) >= 0 && result.indexOf(key) < 0) {
        result.push(key);
      }
    }
    if (result.length === 0) {
      result.push('recommend');
    }
    this.tabs = result.slice(0);
  }

  private isSwiping(): boolean {
    return Date.now() - this.swipeAt < 350;
  }

  private headerHeight(): number {
    let height: number = 56 + this.safeTop + 42;
    if (this.currentTab === 'nearby') {
      height += 26;
    }
    return height;
  }

  private guestGate(): boolean {
    return this.guest && (this.currentTab === 'follow' || this.currentTab === 'circle' ||
      this.currentTab === 'special');
  }

  private allTabs(): string[] {
    return this.tabs.slice(0);
  }

  private groupTitle(tab: string): string {
    const gid: string = tab.substring('group:'.length);
    for (let index = 0; index < this.groups.length; index++) {
      if (this.groups[index].gid === gid) {
        return this.groups[index].title;
      }
    }
    return '分组';
  }
  private tabLabel(tab: string): string {
    if (tab === 'follow') {
      return '关注';
    }
    if (tab === 'recommend') {
      return '推荐';
    }
    if (tab === 'circle') {
      return '好友圈';
    }
    if (tab === 'special') {
      return '特别关注';
    }
    if (tab === 'favorites') {
      return '收藏';
    }
    if (tab.startsWith('group:')) {
      return this.groupTitle(tab);
    }
    return '同城';
  }

  aboutToAppear(): void {
    this.chromeVisible = true;
    this.loadVisibleTabs();
    if (this.tabs.indexOf(this.currentTab) < 0) {
      this.currentTab = this.tabs[0];
    }
    this.load(true);
    this.loadGroups();
  }

  aboutToDisappear(): void {
    if (this.offsetTimer >= 0) {
      clearTimeout(this.offsetTimer);
      this.offsetTimer = -1;
    }
    if (this.slideTimer >= 0) {
      clearTimeout(this.slideTimer);
      this.slideTimer = -1;
    }
  }

  onVisibleTabsChanged(): void {
    this.loadVisibleTabs();
    this.chromeVisible = true;
    if (this.tabs.indexOf(this.currentTab) < 0) {
      this.currentTab = this.tabs[0];
      this.load(true);
    }
  }

  private tabKey(tab: string, active: boolean): string {
    return tab + '|' + (active ? '1' : '0') + '|' + this.tabs.join(',');
  }

  private async loadGroups(): Promise<void> {
    const groups: HoboGroup[] = await HoboRepo.followGroups();
    this.groups = groups;
  }

  private controllerFor(tab: string): HoboFeedController {
    let controller: HoboFeedController | undefined = this.controllers.get(tab);
    if (controller === undefined) {
      controller = new HoboFeedController(tab);
      this.controllers.set(tab, controller);
    }
    return controller;
  }

  private async load(reset: boolean): Promise<void> {
    const controller: HoboFeedController = this.controllerFor(this.currentTab);
    if (this.loading && !reset) {
      return;
    }
    this.loading = true;
    this.errorText = '';
    await controller.load(reset);
    this.loading = false;
    this.errorText = controller.error;
    this.hasMore = controller.hasMore;
    this.itemCount = controller.dataSource.totalCount();
  }

  private async refresh(): Promise<void> {
    this.refreshing = true;
    await this.load(true);
    this.refreshing = false;
  }

  private switchTab(tab: string): void {
    if (this.currentTab === tab) {
      return;
    }
    this.currentTab = tab;
    const controller: HoboFeedController = this.controllerFor(tab);
    this.errorText = '';
    this.hasMore = controller.hasMore;
    this.itemCount = controller.dataSource.totalCount();
    if (!controller.started) {
      this.load(true);
    }
  }

  private settleSlide(): void {
    this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.slideX = 0;
      this.slideAlpha = 1;
    });
  }

  private shiftTab(step: number): void {
    const list: string[] = this.tabs;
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

  onNearbyChanged(): void {
    if (this.currentTab !== 'nearby') {
      return;
    }
    this.controllers.delete('nearby');
    this.load(true);
  }

  onFeedRefreshRequested(): void {
    this.chromeVisible = true;
    FEED_OFFSETS.delete(this.offsetKey());
    try {
      this.feedScroller.scrollTo({
        xOffset: 0,
        yOffset: 0,
        animation: { duration: 0, curve: Curve.Linear }
      });
    } catch (error) {
      hilog.warn(DOMAIN, 'HoboFeedPage', 'scroll top failed');
    }
    this.refresh();
  }

  private nearbyLabel(): string {
    const settings: HoboSettings = HoboSettings.load();
    return settings.nearbyName.length > 0 ? settings.nearbyName : '上海';
  }

  private openNearbyCities(): void {
    this.pathStack.pushDestinationByName('HoboNearbyCities', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open cities failed: %{public}s', error.message);
      });
  }

  private openStatus(id: string): void {
    if (this.isSwiping()) {
      return;
    }
    if (this.useSplitDetail) {
      this.onSelectStatus(id);
      return;
    }
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    if (uid.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openImages(pics: HoboPic[], index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < pics.length; i++) {
      urls.push(pics[i].large.length > 0 ? pics[i].large : pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open image failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    HoboLinkOpener.open(this.pathStack, url);
  }

  private openVideo(status: HoboStatus): void {
    if (this.isSwiping()) {
      return;
    }
    const url: string = status.media.streamUrlHd.length > 0
      ? status.media.streamUrlHd : status.media.streamUrl;
    if (url.length === 0) {
      this.openStatus(status.id);
      return;
    }
    this.pathStack.pushDestinationByName('HoboVideo', new HoboVideoRouteParam(
      url, status.media.coverUrl, status.textPlain, status.media.streamUrlHd, status.media.streamUrl.length > 0 ? status.media.streamUrl : status.media.mp4_720p))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open video failed: %{public}s', error.message);
      });
  }

  private openSettings(): void {
    this.pathStack.pushDestinationByName('HoboSettings', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open settings failed: %{public}s', error.message);
      });
  }

  private openSearch(): void {
    this.pathStack.pushDestinationByName('HoboSearch', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open search failed: %{public}s', error.message);
      });
  }

  private openFavorites(): void {
    this.pathStack.pushDestinationByName('HoboFavorites', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open favorites failed: %{public}s', error.message);
      });
  }

  private openNotifications(): void {
    this.pathStack.pushDestinationByName('HoboNotifications', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open notifications failed: %{public}s', error.message);
      });
  }

  private openHistory(): void {
    this.pathStack.pushDestinationByName('HoboHistory', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open history failed: %{public}s', error.message);
      });
  }

  private openSuperTopicHub(): void {
    this.pathStack.pushDestinationByName('HoboSuperTopicHub', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open super topic failed: %{public}s', error.message);
      });
  }

  private openCompose(): void {
    this.pathStack.pushDestinationByName('HoboCompose', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open compose failed: %{public}s', error.message);
      });
  }

  private openLogin(): void {
    this.pathStack.pushDestinationByName('HoboLogin', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open login failed: %{public}s', error.message);
      });
  }

  private async reportWriteError(error: Error): Promise<void> {
    const raw: string = HoboRepo.messageOf(error);
    const expired: boolean = HoboRepo.isAuthExpired(raw);
    this.getUIContext().getPromptAction().showToast({
      message: expired ? '登录状态已失效，请重新登录' : raw
    });
    if (expired) {
      await HoboRepo.logout();
    }
  }

  private async toggleLike(status: HoboStatus): Promise<void> {
    if (this.pendingLikes.has(status.id)) {
      return;
    }
    this.pendingLikes.add(status.id);
    const wasLiked: boolean = status.liked;
    const count: number = status.attitudesCount;
    status.liked = !wasLiked;
    status.attitudesCount = wasLiked ? Math.max(0, count - 1) : count + 1;
    this.controllerFor(this.currentTab).replace(status);
    try {
      await HoboRepo.like(status.id, status.mid, wasLiked);
    } catch (error) {
      status.liked = wasLiked;
      status.attitudesCount = count;
      this.controllerFor(this.currentTab).replace(status);
      await this.reportWriteError(error as Error);
    } finally {
      this.pendingLikes.delete(status.id);
    }
  }

  private repostStatus(status: HoboStatus): void {
    this.pathStack.pushDestinationByName('HoboCompose', new HoboRepostRouteParam(
      status.id, status.mid, status.user.screenName, status.textPlain))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboFeedPage', 'open repost compose failed: %{public}s', error.message);
      });
  }

  private async toggleFavorite(status: HoboStatus): Promise<void> {
    const wasFavorite: boolean = status.favorited;
    status.favorited = !wasFavorite;
    this.controllerFor(this.currentTab).replace(status);
    try {
      const result: HoboFavoriteResult = await HoboRepo.toggleFavorite(status);
      status.favorited = result.favorited;
      this.controllerFor(this.currentTab).replace(status);
      if (result.syncError.length > 0) {
        this.getUIContext().getPromptAction().showToast({
          message: result.favorited ? '已收藏（' + result.syncError + '）' : '收藏失败：' + result.syncError
        });
        if (HoboRepo.isAuthExpired(result.syncError)) {
          await HoboRepo.logout();
        }
      }
    } catch (error) {
      status.favorited = wasFavorite;
      this.controllerFor(this.currentTab).replace(status);
      await this.reportWriteError(error as Error);
    }
  }

  private copyStatus(status: HoboStatus): void {
    HoboClipboard.copy(status.textPlain);
    this.getUIContext().getPromptAction().showToast({ message: '已复制微博正文' });
  }

  private showStatusActions(status: HoboStatus): void {
    const sheets: SheetInfo[] = [
      {
        title: '复制正文',
        action: () => {
          this.copyStatus(status);
        }
      },
      {
        title: status.favorited ? '取消收藏' : '收藏',
        action: () => {
          this.toggleFavorite(status);
        }
      },
      {
        title: '查看详情 / 转发',
        action: () => {
          this.openStatus(status.id);
        }
      },
      {
        title: '编辑历史',
        action: () => {
          this.pathStack.pushDestinationByName('HoboEditHistory', new HoboEditHistoryRouteParam(
            status.mid.length > 0 ? status.mid : status.id, status.textPlain))
            .catch((error: BusinessError) => {
              hilog.warn(DOMAIN, 'HoboFeedPage', 'open edit history failed: %{public}s', error.message);
            });
        }
      }
    ];
    if (HoboSession.uid().length > 0 && status.user.id === HoboSession.uid()) {
      sheets.push({
        title: '删除这条微博',
        action: () => {
          this.deleteStatus(status);
        }
      });
    }
    this.getUIContext().showActionSheet({
      title: '微博操作',
      message: status.textPlain.length > 40 ? status.textPlain.substring(0, 40) + '…' : status.textPlain,
      sheets: sheets,
      confirm: {
        value: '取消',
        action: () => {
          return;
        }
      }
    });
  }

  private async deleteStatus(status: HoboStatus): Promise<void> {
    try {
      const ok: boolean = await HoboRepo.deleteStatus(status.mid);
      if (ok) {
        this.getUIContext().getPromptAction().showToast({ message: '已删除' });
        this.load(true);
      } else {
        this.getUIContext().getPromptAction().showToast({ message: '删除失败' });
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({
        message: HoboRepo.messageOf(error as Error)
      });
    }
  }

  @Builder
  tabChip(tab: string) {
    HoboPillChip({
      chipLabel: this.tabLabel(tab),
      isActive: this.currentTab === tab,
      onChipTap: () => {
        this.switchTab(tab);
      }
    })
  }

  @Builder
  barIcon(icon: Resource, action: () => void) {
    Stack() {
      SymbolGlyph(icon)
        .fontSize(24)
        .fontColor([$r('app.color.hobo_text')])
    }
    .width(38)
    .height(38)
    .borderRadius(19)
    .onClick(action)
  }

  @Builder
  composeButton() {
    Stack() {
      SymbolGlyph($r('sys.symbol.plus'))
        .fontSize(24)
        .fontColor([Color.White])
    }
    .width(38)
    .height(38)
    .borderRadius(19)
    .backgroundColor(this.accent)
    .shadow({ radius: 14, color: '#33FF8200', offsetX: 0, offsetY: 4 })
    .onClick(() => this.openCompose())
  }

  @Builder
  topBarBlock() {
    Row({ space: 4 }) {
      this.composeButton()
      Blank()
      this.barIcon($r('sys.symbol.diamond'), () => this.openSuperTopicHub())
      this.barIcon($r('sys.symbol.clock_arrow_2_circlepath'), () => this.openHistory())
      this.barIcon($r('sys.symbol.star'), () => this.openFavorites())
      this.barIcon($r('sys.symbol.wrench_and_screwdriver'), () => this.openSettings())
    }
    .width('100%')
    .height(56 + this.safeTop)
    .padding({ left: 16, right: 12, top: this.safeTop, bottom: 0 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  tabsBlock() {
    Scroll() {
      Row({ space: 8 }) {
        ForEach(this.allTabs(), (tab: string) => {
          this.tabChip(tab)
        }, (tab: string): string => this.tabKey(tab, this.currentTab === tab))
      }
      .padding({ left: 16, right: 16 })
    }
    .width('100%')
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .padding({ bottom: 10 })
  }

  @Builder
  nearbyBlock() {
    if (this.currentTab === 'nearby') {
      Row({ space: 8 }) {
        Text('当前城市：' + this.nearbyLabel())
          .fontSize(12)
          .fontColor($r('app.color.hobo_text_secondary'))
        Blank()
        Text('切换城市')
          .fontSize(12)
          .fontColor(this.accent)
          .onClick(() => this.openNearbyCities())
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 2, bottom: 6 })
    }
  }

  @Builder
  headerBlock() {
    Column() {
      this.topBarBlock()
      this.tabsBlock()
      this.nearbyBlock()
    }
    .width('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }

  @Builder
  emptyFeed() {
    Column({ space: 12 }) {
      SymbolGlyph($r('sys.symbol.line_3_horizontal'))
        .fontSize(46)
        .fontColor([$r('app.color.hobo_text_tertiary')])
      Text('还没有微博')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
      Text('下拉刷新试试')
        .fontSize(14)
        .fontColor($r('app.color.hobo_text_secondary'))
    }
    .width('100%')
    .height(420)
    .justifyContent(FlexAlign.Center)
  }

  private cardCoverUrl(status: HoboStatus): string {
    if (status.pics.length > 0) {
      const first = status.pics[0];
      return first.large.length > 0 ? first.large : first.url;
    }
    if (status.media.coverUrl.length > 0) {
      return status.media.coverUrl;
    }
    return '';
  }

  private cardMediaRatio(status: HoboStatus): number {
    let width: number = 0;
    let height: number = 0;
    if (status.pics.length > 0) {
      width = status.pics[0].width;
      height = status.pics[0].height;
    }
    if (width <= 0 || height <= 0) {
      return 1.3;
    }
    const ratio: number = width / height;
    if (ratio < 0.65) {
      return 0.65;
    }
    if (ratio > 1.6) {
      return 1.6;
    }
    return ratio;
  }

  private cardMediaWidth(status: HoboStatus): string {
    const ratio: number = this.cardMediaRatio(status);
    if (ratio >= 1.2) {
      return '100%';
    }
    if (ratio >= 0.9) {
      return '78%';
    }
    return '62%';
  }

  private durationText(raw: number): string {
    let total: number = Math.floor(raw);
    if (total >= 10000) {
      total = Math.floor(total / 1000);
    }
    const minutes: number = Math.floor(total / 60);
    const seconds: number = total % 60;
    return minutes.toString() + ':' + (seconds < 10 ? '0' : '') + seconds.toString();
  }

  private waterfallColumns(): string {
    if (this.waterfallMode && this.windowWidth >= 840) {
      if (this.windowWidth >= 1100) {
        return '1fr 1fr 1fr 1fr';
      }
      return '1fr 1fr 1fr';
    }
    return '1fr 1fr';
  }

  private waterfallColumnCount(): number {
    if (this.waterfallMode && this.windowWidth >= 840) {
      return this.windowWidth >= 1100 ? 4 : 3;
    }
    return 2;
  }

  @Builder
  waterfallMedia(status: HoboStatus) {
    if (this.cardCoverUrl(status).length > 0) {
      Stack({ alignContent: Alignment.Center }) {
        Image(this.cardCoverUrl(status))
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
        if (status.media.streamUrl.length > 0) {
          Column() {
            Text('▶')
              .fontSize(16)
              .fontColor(Color.White)
              .margin({ left: 2 })
          }
          .width(34)
          .height(34)
          .borderRadius(17)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#4D000000')

          if (status.media.duration > 0) {
            Row() {
              Text(this.durationText(status.media.duration))
                .fontSize(10)
                .fontColor(Color.White)
                .backgroundColor('#66000000')
                .borderRadius(6)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.End)
            .alignItems(VerticalAlign.Bottom)
            .padding(6)
            .hitTestBehavior(HitTestMode.None)
          }
        }
      }
      .width(this.cardMediaWidth(status))
      .aspectRatio(this.cardMediaRatio(status))
      .borderRadius(10)
      .clip(true)
      .backgroundColor($r('app.color.hobo_bg_secondary'))
      .onClick(() => {
        if (status.media.streamUrl.length > 0) {
          this.openVideo(status);
        } else if (status.pics.length > 0) {
          this.openImages(status.pics, 0);
        } else {
          this.openStatus(status.id);
        }
      })
    }
  }

  @Builder
  waterfallAction(icon: Resource, count: string, active: boolean, action: () => void) {
    Row({ space: 4 }) {
      SymbolGlyph(icon)
        .fontSize(16)
        .fontColor([active ? this.accent : $r('app.color.hobo_text_secondary')])
      if (count.length > 0) {
        Text(count)
          .fontSize(11)
          .fontColor(active ? this.accent : $r('app.color.hobo_text_secondary'))
      }
    }
    .onClick(action)
  }

  @Builder
  waterfallActions(status: HoboStatus) {
    Row() {
      this.waterfallAction($r('sys.symbol.arrow_2_circlepath'),
        HoboFormat.compactNumber(status.repostsCount), false, () => {
          this.repostStatus(status);
        })
      this.waterfallAction($r('sys.symbol.ellipsis_message'),
        HoboFormat.compactNumber(status.commentsCount), false, () => {
          this.openStatus(status.id);
        })
      this.waterfallAction(status.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'),
        HoboFormat.compactNumber(status.attitudesCount), status.liked, () => {
          this.toggleLike(status);
        })
    }
    .width('100%')
    .height(28)
    .justifyContent(FlexAlign.SpaceBetween)
  }

  private retweetedRows(pics: HoboPic[]): HoboPic[][] {
    const result: HoboPic[][] = [];
    for (let index = 0; index < pics.length && index < 9; index += 3) {
      const row: HoboPic[] = [];
      for (let offset = 0; offset < 3; offset++) {
        const position: number = index + offset;
        if (position < pics.length && position < 9) {
          row.push(pics[position]);
        }
      }
      result.push(row);
    }
    return result;
  }

  private hasRetweetedVideo(retweeted: HoboStatus): boolean {
    return retweeted.media.streamUrl.length > 0;
  }

  @Builder
  retweetedImageGrid(retweeted: HoboStatus) {
    if (retweeted.pics.length > 0) {
      Column({ space: 4 }) {
        ForEach(this.retweetedRows(retweeted.pics), (row: HoboPic[], rowIndex: number) => {
          Row({ space: 4 }) {
            ForEach(row, (pic: HoboPic, colIndex: number) => {
              Stack({ alignContent: Alignment.Center }) {
                Image(pic.large.length > 0 ? pic.large : pic.url)
                  .width('100%')
                  .height('100%')
                  .objectFit(ImageFit.Cover)
                if (rowIndex * 3 + colIndex === 8 && retweeted.pics.length > 9) {
                  Column() {
                    Text('+' + (retweeted.pics.length - 9).toString())
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                  }
                  .width('100%')
                  .height('100%')
                  .justifyContent(FlexAlign.Center)
                  .backgroundColor('#66000000')
                }
              }
              .width('32%')
              .aspectRatio(1)
              .borderRadius(8)
              .clip(true)
              .backgroundColor($r('app.color.hobo_bg_secondary'))
              .onClick(() => {
                this.openImages(retweeted.pics, rowIndex * 3 + colIndex);
              })
            }, (pic: HoboPic, colIndex: number): string => pic.pid + colIndex.toString())
          }
          .width('100%')
        }, (row: HoboPic[], rowIndex: number): string => rowIndex.toString())
      }
      .width('100%')
    }
  }

  @Builder
  retweetedVideoBlock(retweeted: HoboStatus) {
    if (this.hasRetweetedVideo(retweeted)) {
      Stack({ alignContent: Alignment.Center }) {
        Image(retweeted.media.coverUrl)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
        Column() {
          Text('▶')
            .fontSize(18)
            .fontColor(Color.White)
            .margin({ left: 3 })
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#4D000000')
      }
      .width('100%')
      .aspectRatio(1.4)
      .borderRadius(8)
      .clip(true)
      .backgroundColor($r('app.color.hobo_bg_secondary'))
      .onClick(() => {
        this.openVideo(retweeted);
      })
    }
  }

  @Builder
  retweetedBlock(retweeted: HoboStatus) {
    Column({ space: 6 }) {
      Row({ space: 4 }) {
        Text('@' + retweeted.user.screenName)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.accent)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: 150 })
        if (retweeted.user.verified) {
          Text('V')
            .fontSize(9)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .width(14)
            .height(14)
            .textAlign(TextAlign.Center)
            .borderRadius(7)
            .backgroundColor('#E8A33D')
        }
      }
      .width('100%')
      .onClick(() => {
        this.openUser(retweeted.user.id);
      })

      HoboRichText({
        textHtml: retweeted.text.length > 0 ? retweeted.text : ' ',
        fontSizeValue: 12,
        onOpenLink: (url: string) => {
          this.openLink(url);
        }
      })
      this.retweetedImageGrid(retweeted)
      this.retweetedVideoBlock(retweeted)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(10)
    .borderRadius(12)
    .backgroundColor($r('app.color.hobo_bg'))
    .clip(true)
    .onClick(() => {
      this.openStatus(retweeted.id);
    })
  }

  @Builder
  waterfallCard(status: HoboStatus) {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        HoboAvatar({
          avatarUrl: status.user.avatar,
          sizeValue: 30,
          onOpen: () => {
            this.openUser(status.user.id);
          }
        })
        Column({ space: 2 }) {
          Text(status.user.screenName.length > 0 ? status.user.screenName : '微博')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
          Text(HoboFormat.metaLine(status.createdAt, status.source, status.region))
            .fontSize(10)
            .fontColor($r('app.color.hobo_text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Text('…')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text_tertiary'))
          .width(22)
          .height(22)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.showStatusActions(status);
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      HoboRichText({
        textHtml: status.text.length > 0 ? status.text : ' ',
        fontSizeValue: 13,
        onOpenLink: (url: string) => {
          this.openLink(url);
        }
      })

      if (status.isLongText) {
        Text('展开全文')
          .fontSize(12)
          .fontColor(this.accent)
          .onClick(() => {
            this.openStatus(status.id);
          })
      }

      if (status.retweeted !== null) {
        this.retweetedBlock(status.retweeted)
      }
      this.waterfallMedia(status)
      this.waterfallActions(status)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(10)
    .borderRadius(16)
    .backgroundColor($r('app.color.hobo_surface'))
    .clip(true)
  }

  @Builder
  waterfallList(feedTab: string) {
    Column() {
      WaterFlow({ scroller: this.feedScroller }) {
        LazyForEach(this.controllerFor(feedTab).dataSource, (status: HoboStatus, index: number) => {
          FlowItem() {
            this.waterfallCard(status)
          }
          .width('100%')
          .margin({ top: index < this.waterfallColumnCount() ? this.headerHeight() : 0 })
          .onClick(() => this.openStatus(status.id))
        }, (status: HoboStatus): string => status.id + '|' + (status.liked ? '1' : '0') +
          '|' + status.attitudesCount + '|' + status.repostsCount + '|' + (status.favorited ? '1' : '0'))
      }
      .onAppear(() => {
        this.restoreOffset(100);
      })
      .columnsTemplate(this.waterfallColumns())
      .columnsGap(12)
      .rowsGap(14)
      .cachedCount(2)
      .width('100%')
      .layoutWeight(1)
      .padding({ top: 0, bottom: 0 })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
        this.rememberOffset();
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
      })
      .onReachEnd(() => {
        if (this.hasMore && !this.loading) {
          this.load(false);
        }
      })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 14, right: 14 })
  }

  @Builder
  feedList(feedTab: string) {
    List({ space: 14, scroller: this.feedScroller }) {
      ListItem() {
        Row()
          .width('100%')
          .height(this.headerHeight())
      }

      LazyForEach(this.controllerFor(feedTab).dataSource, (status: HoboStatus) => {
        ListItem() {
          Column() {
            HoboStatusCard({
              status: status,
              onOpenStatus: () => this.openStatus(status.id),
              onOpenUser: () => this.openUser(status.user.id),
              onOpenImage: (index: number) => this.openImages(status.pics, index),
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
                  this.openImages(status.retweeted.pics, index);
                }
              },
              onOpenRetweetedVideo: () => {
                if (status.retweeted !== null) {
                  this.openVideo(status.retweeted);
                }
              },
              onLike: () => this.toggleLike(status),
              onComment: () => this.openStatus(status.id),
              onRepost: () => this.repostStatus(status),
              onFavorite: () => this.toggleFavorite(status),
              onExpand: () => this.openStatus(status.id),
              onLongPress: () => {
                this.showStatusActions(status);
              }
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
        }
      }, (status: HoboStatus): string => status.id + '|' + (status.liked ? '1' : '0') +'|' + status.attitudesCount + '|' + status.repostsCount + '|' + (status.favorited ? '1' : '0'))
      if (this.loading) {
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
      } else if (this.errorText.length > 0) {
        ListItem() {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.load(true)
          })
        }
        .height(240)
      } else if (!this.hasMore && this.itemCount > 0) {
        ListItem() {
          Text('没有更多了')
            .fontSize(11)
            .fontColor($r('app.color.hobo_text_tertiary'))
            .width('100%')
            .textAlign(TextAlign.Center)
            .height(40)
        }
      } else if (!this.loading && this.errorText.length === 0 && this.itemCount === 0) {
        ListItem() {
          this.emptyFeed()
        }
      }
      ListItem() {
        Row()
          .width('100%')
          .height(80 + this.safeBottom)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .onAppear(() => {
      this.restoreOffset(100);
    })
    .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
      this.rememberOffset();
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
    })
    .onReachEnd(() => {
      if (this.hasMore && !this.loading) {
        this.load(false);
      }
    })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        if (this.guestGate()) {
          this.headerBlock()
          Column({ space: 12 }) {
            Text('登录后可以看关注流')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.hobo_text'))
            Text('访客模式只能浏览推荐内容')
              .fontSize(12)
              .fontColor($r('app.color.hobo_text_secondary'))
            Button($r('app.string.hobo_go_login'))
              .fontSize(13)
              .height(36)
              .borderRadius(18)
              .backgroundColor(this.accent)
              .onClick(() => this.openLogin())
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.waterfallMode) {
          if (this.loading && this.itemCount === 0) {
            Column() {
              HoboStateView({ loading: true })
            }
            .layoutWeight(1)
          } else if (this.errorText.length > 0 && this.itemCount === 0) {
            Column() {
              HoboStateView({
                errorMessage: this.errorText,
                onRetry: () => this.load(true)
              })
            }
            .layoutWeight(1)
          } else if (this.itemCount === 0) {
            Column() {
              this.emptyFeed()
            }
            .layoutWeight(1)
          } else {
            ForEach([this.currentTab], (feedTab: string) => {
              this.waterfallList(feedTab)
            }, (feedTab: string): string => feedTab + '-' + (this.waterfallMode ? '1' : '0'))
          }
        } else {
          ForEach([this.currentTab], (feedTab: string) => {
            Refresh({ refreshing: $$this.refreshing }) {
              this.feedList(feedTab)
            }
            .layoutWeight(1)
            .onRefreshing(() => this.refresh())
          }, (feedTab: string): string => feedTab)
        }
      }
      .width('100%')
      .height('100%')
      .translate({ x: this.slideX })
      .opacity(this.slideAlpha)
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

      if (!this.guestGate()) {
        Column() {
          this.headerBlock()
        }
        .width('100%')
        .translate({ y: this.chromeVisible ? 0 : -this.headerHeight() })
        .opacity(this.chromeVisible ? 1 : 0)
        .hitTestBehavior(this.chromeVisible ? HitTestMode.Default : HitTestMode.None)
        .animation({ duration: 220, curve: Curve.EaseInOut })
      }
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .backgroundColor($r('app.color.hobo_bg'))
  }
}
