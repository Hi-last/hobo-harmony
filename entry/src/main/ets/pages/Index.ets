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
  private pathStack: NavPathStack = new NavPathStack();
  private mainWindow: window.Window | null = null;

  aboutToAppear(): void {
    this.bootstrap();
    this.watchWindowSize();
  }

  aboutToDisappear(): void {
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
      this.isTablet = tablet;
    }
    AppStorage.setOrCreate('hoboWindowWidth', widthVp);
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
      AppStorage.setOrCreate('hoboGlassLevel', settings.glassLevel);
      AppStorage.setOrCreate('hoboBottomGlass', settings.bottomGlass);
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
          HoboTabletShell()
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
