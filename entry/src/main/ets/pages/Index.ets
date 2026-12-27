import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboRepo } from '../hobo/data/HoboRepo';
import { HoboAccount } from '../hobo/data/HoboModels';
import { HoboFileStore } from '../hobo/data/HoboFileStore';
import { HoboNotifier } from '../hobo/data/HoboNotifier';
import { HoboSession } from '../hobo/data/HoboSession';
import { HoboSettings } from '../hobo/data/HoboSettings';
import { HoboStore } from '../hobo/data/HoboStore';
import { HoboPalette } from '../hobo/utils/HoboPalette';
import { HoboTheme } from '../hobo/utils/HoboTheme';
import { HoboStatusRouteParam } from '../hobo/model/HoboRouteParams';
import { HoboLoginView } from '../hobo/ui/pages/HoboLoginView';
import { HoboMainTabs } from '../hobo/ui/shell/HoboMainTabs';
import { HoboTabletShell } from '../hobo/ui/shell/HoboTabletShell';

const DOMAIN: number = 0x0120;

@Entry
@Component
struct Index {
  @State booting: boolean = true;
  @State isTablet: boolean = false;
  @StorageLink('hoboLoggedIn') @Watch('onAuthChanged') loggedIn: boolean = false;
  @StorageLink('hoboBackgroundUri') backgroundUri: string = '';
  @StorageLink('hoboBackgroundBlur') backgroundBlur: number = 0;
  @StorageProp('hoboTabletDetailId') tabletDetailId: string = '';
  private pathStack: NavPathStack = new NavPathStack();
  private tabletStack: NavPathStack | null = null;
  private mainWindow: window.Window | null = null;
  private destroyed: boolean = false;

  aboutToAppear(): void {
    this.destroyed = false;
    AppStorage.setOrCreate('hoboTabletDetailId', '');
    if (AppStorage.get<number>('hoboShellIndex') === undefined) {
      AppStorage.setOrCreate('hoboShellIndex', 0);
    }
    if (AppStorage.get<string>('hoboFeedTab') === undefined) {
      AppStorage.setOrCreate('hoboFeedTab', 'follow');
    }
    if (AppStorage.get<number>('hoboDiscoverBoard') === undefined) {
      AppStorage.setOrCreate('hoboDiscoverBoard', 1);
    }
    if (AppStorage.get<string>('hoboMyTab') === undefined) {
      AppStorage.setOrCreate('hoboMyTab', 'about');
    }
    if (AppStorage.get<number>('hoboMsgTab') === undefined) {
      AppStorage.setOrCreate('hoboMsgTab', 0);
    }
    if (AppStorage.get<number>('hoboMsgSubTab') === undefined) {
      AppStorage.setOrCreate('hoboMsgSubTab', 0);
    }
    this.bootstrap();
    this.watchWindowSize();
  }

  onBackPress(): boolean {
    if (this.isTablet && this.tabletDetailId.length > 0) {
      AppStorage.setOrCreate('hoboTabletDetailId', '');
      return true;
    }
    return false;
  }

  aboutToDisappear(): void {
    this.destroyed = true;
    HoboNotifier.stop();
    if (this.mainWindow !== null) {
      try {
        this.mainWindow.off('windowSizeChange');
      } catch (error) {
        hilog.warn(DOMAIN, 'Index', 'off windowSizeChange failed');
      }
      this.mainWindow = null;
    }
  }

  private watchWindowSize(): void {
    try {
      window.getLastWindow(this.getUIContext().getHostContext() as common.UIAbilityContext)
        .then((win: window.Window) => {
          if (this.destroyed) {
            return;
          }
          this.mainWindow = win;
          this.refreshSafeInsets(win);
          win.on('windowSizeChange', (size: window.Size) => {
            this.applyWindowWidth(this.getUIContext().px2vp(size.width));
            this.refreshSafeInsets(win);
          });
        })
        .catch(() => {
          hilog.warn(DOMAIN, 'Index', 'window size listener unavailable');
        });
    } catch (error) {
      hilog.warn(DOMAIN, 'Index', 'window listener setup failed');
    }
  }

  private refreshSafeInsets(win: window.Window): void {
    try {
      const topArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const bottomArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const topVp: number = this.getUIContext().px2vp(topArea.topRect.height);
      const bottomVp: number = this.getUIContext().px2vp(bottomArea.bottomRect.height);
      AppStorage.setOrCreate('hoboSafeTop', topVp > 0 ? topVp : 0);
      AppStorage.setOrCreate('hoboSafeBottom', bottomVp > 0 ? bottomVp : 0);
    } catch (error) {
      hilog.warn(DOMAIN, 'Index', 'get safe area failed');
    }
  }

  private applyWindowWidth(widthVp: number): void {
    if (widthVp <= 0) {
      return;
    }
    const mode: string = HoboSettings.load().tabletMode;
    const tablet: boolean = mode === 'tablet' || (mode !== 'phone' && widthVp >= 840);
    if (tablet !== this.isTablet) {
      if (!tablet) {
        this.carryTabletPageToPhone();
      }
      this.isTablet = tablet;
    }
    AppStorage.setOrCreate('hoboWindowWidth', widthVp);
  }

  private carryTabletPageToPhone(): void {
    const detailId: string = AppStorage.get<string>('hoboTabletDetailId') ?? '';
    if (detailId.length > 0) {
      this.pathStack.pushPathByName('HoboStatusDetail', new HoboStatusRouteParam(detailId), false);
      AppStorage.setOrCreate('hoboTabletDetailId', '');
    }
    const stack: NavPathStack | null = this.tabletStack;
    if (stack === null) {
      return;
    }
    const names: string[] = stack.getAllPathName();
    for (let i = 0; i < names.length; i++) {
      const raw: Object | undefined = stack.getParamByIndex(i) as Object | undefined;
      this.pathStack.pushPathByName(names[i], raw === undefined ? null : raw, false);
    }
    if (names.length > 0) {
      stack.clear();
    }
    this.tabletStack = null;
  }

  onAuthChanged(): void {
    if (this.loggedIn) {
      HoboNotifier.start(HoboSettings.load().notificationInterval);
    } else {
      HoboNotifier.stop();
      this.pathStack.clear();
    }
  }

  private async bootstrap(): Promise<void> {
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        this.booting = false;
        return;
      }
      const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      await HoboStore.init(context);
      HoboFileStore.init(context);
      await HoboNotifier.init(context);
      HoboTheme.attach(context.getApplicationContext());
      const systemDark: boolean =
        context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      HoboTheme.apply(HoboStore.getThemeMode(), systemDark);
      HoboSession.setVisitor(HoboStore.getVisitorCookie());
      const settings: HoboSettings = HoboSettings.load();
      AppStorage.setOrCreate('hoboFontScale', settings.bodyScale);
      AppStorage.setOrCreate('hoboAccentColor',
        HoboPalette.fromHsv(settings.hue, settings.saturation, settings.brightness));
      AppStorage.setOrCreate('hoboBackgroundUri', settings.backgroundUri);
      AppStorage.setOrCreate('hoboBackgroundBlur', settings.backgroundBlur);
      AppStorage.setOrCreate('hoboWaterfallMode', settings.waterfallMode);
      AppStorage.setOrCreate('hoboAutoHideBars', settings.autoHideBars);
      const displayInfo: display.Display = display.getDefaultDisplaySync();
      const widthVp: number = this.getUIContext().px2vp(displayInfo.width);
      AppStorage.setOrCreate('hoboWindowWidth', widthVp);
      this.isTablet = settings.tabletMode === 'tablet' ||
        (settings.tabletMode !== 'phone' && widthVp >= 840);
      const restored: boolean = await HoboRepo.restore();
      if (restored) {
        AppStorage.setOrCreate('hoboUid', HoboSession.uid());
        AppStorage.setOrCreate('hoboGuest', false);
        AppStorage.setOrCreate('hoboLoggedIn', true);
        const self: HoboAccount | null = await HoboRepo.selfAccount();
        if (self !== null) {
          AppStorage.setOrCreate('hoboName', self.name);
          AppStorage.setOrCreate('hoboAvatar', self.avatar);
        }
      } else {
        AppStorage.setOrCreate('hoboUid', '');
        AppStorage.setOrCreate('hoboGuest', false);
        AppStorage.setOrCreate('hoboLoggedIn', false);
      }
    } catch (error) {
      hilog.error(DOMAIN, 'Index', 'bootstrap failed');
    }
    this.booting = false;
  }

  private onLoginSuccess(): void {
    this.booting = false;
  }

  private backgroundSource(): string {
    if (this.backgroundUri.startsWith('file://')) {
      return this.backgroundUri;
    }
    return 'file://' + this.backgroundUri;
  }

  build() {
    Stack() {
      if (this.backgroundUri.length > 0) {
        Image(this.backgroundSource())
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .blur(this.backgroundBlur)
      }
      Navigation(this.pathStack) {
        if (this.booting) {
          Column({ space: 14 }) {
            LoadingProgress()
              .width(40)
              .height(40)
              .color($r('app.color.hobo_accent'))
            Text('Hobo')
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.hobo_text'))
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.hobo_bg'))
        } else if (!this.loggedIn) {
          HoboLoginView({ onLoginSuccess: () => this.onLoginSuccess(), pathStack: this.pathStack })
        } else if (this.isTablet) {
          HoboTabletShell({
            onStackReady: (stack: NavPathStack) => {
              this.tabletStack = stack;
            }
          })
        } else {
          HoboMainTabs({ pathStack: this.pathStack })
        }
      }
      .hideTitleBar(true)
      .mode(NavigationMode.Stack)
      .backgroundColor(Color.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
