import { HoboDiscoverPage } from '../pages/HoboDiscoverPage';
import { HoboFeedPage } from '../pages/HoboFeedPage';
import { HoboMessagesPage } from '../pages/HoboMessagesPage';
import { HoboMyPage } from '../pages/HoboMyPage';

@Extend(Text)
function tabLabelStyle(active: boolean, accentColor: string) {
  .fontSize(11)
  .fontWeight(active ? FontWeight.Medium : FontWeight.Normal)
  .fontColor(active ? accentColor : $r('app.color.hobo_text_secondary'))
  .margin({ top: 2 })
}

@Component
export struct HoboMainTabs {
  pathStack: NavPathStack = new NavPathStack();
  @State currentIndex: number = 0;
  @StorageLink('hoboGlassLevel') glassLevel: number = 1;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageProp('hoboAvatar') avatar: string = '';
  @StorageLink('hoboChromeVisible') chromeVisible: boolean = true;
  @StorageLink('hoboBottomGlass') bottomGlass: boolean = false;
  @StorageProp('hoboSafeBottom') safeBottom: number = 0;
  @State pressedIndex: number = -1;
  private tabsController: TabsController = new TabsController();
  private lastTapTime: number = 0;
  private lastTapIndex: number = -1;

  private barColor(): ResourceColor {
    if (this.glassLevel === 0) {
      return '#E6FFFFFF';
    }
    if (this.glassLevel === 2) {
      return $r('app.color.hobo_surface');
    }
    return '#F2FFFFFF';
  }

  private barBlur(): BlurStyle {
    if (this.glassLevel === 0) {
      return BlurStyle.Thin;
    }
    if (this.glassLevel === 1) {
      return BlurStyle.Regular;
    }
    return BlurStyle.NONE;
  }

  private tabColor(index: number): ResourceColor {
    if (this.currentIndex === index) {
      return this.accent;
    }
    return $r('app.color.hobo_text_secondary');
  }

  private softAccent(): string {
    return '#1F' + this.accent.substring(1);
  }

  private switchTo(index: number): void {
    this.chromeVisible = true;
    this.currentIndex = index;
    this.tabsController.changeIndex(index);
  }

  private onTabTap(index: number): void {
    const now: number = Date.now();
    const isDouble: boolean = this.lastTapIndex === index && (now - this.lastTapTime) < 320;
    this.lastTapTime = now;
    this.lastTapIndex = index;
    if (isDouble && index === 0) {
      const current: number = AppStorage.get<number>('hoboFeedRefreshVersion') ?? 0;
      AppStorage.setOrCreate('hoboFeedRefreshVersion', current + 1);
    }
    this.switchTo(index);
  }

  @Builder
  tabContent(title: ResourceStr, icon: Resource, index: number, useAvatar: boolean) {
    if (useAvatar && this.avatar.length > 0) {
      Image(this.avatar)
        .width(24)
        .height(24)
        .borderRadius(12)
        .objectFit(ImageFit.Cover)
        .border({ width: this.currentIndex === index ? 1.5 : 0, color: this.accent })
    } else {
      SymbolGlyph(icon)
        .fontSize(22)
        .fontColor([this.tabColor(index)])
    }
    Text(title)
      .tabLabelStyle(this.currentIndex === index, this.accent)
  }

  @Builder
  tabItem(title: ResourceStr, icon: Resource, index: number, useAvatar: boolean) {
    Column() {
      this.tabContent(title, icon, index, useAvatar)
    }
    .layoutWeight(1)
    .height(56)
    .justifyContent(FlexAlign.Center)
    .borderRadius(28)
    .backgroundColor(this.currentIndex === index ? this.softAccent() : Color.Transparent)
    .scale({ x: this.pressedIndex === index ? 0.94 : 1, y: this.pressedIndex === index ? 0.94 : 1 })
    .animation({ duration: 180, curve: Curve.FastOutSlowIn })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressedIndex = index;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.pressedIndex = -1;
      }
    })
    .onClick(() => this.onTabTap(index))
  }

  @Builder
  glassTabItem(title: ResourceStr, icon: Resource, index: number, useAvatar: boolean) {
    Stack({ alignContent: Alignment.Center }) {
      if (this.currentIndex === index) {
        Row()
          .width('100%')
          .height('100%')
          .borderRadius(24)
          .linearGradient({
            angle: 145,
            colors: [
              ['#66FFFFFF', 0],
              [this.softAccent(), 0.52],
              ['#1AFFFFFF', 1]
            ]
          })
          .border({ width: 1, color: '#B3FFFFFF' })
          .shadow({ radius: 12, color: this.softAccent(), offsetX: 0, offsetY: 3 })
          .blur(0.2)
      }
      Column() {
        this.tabContent(title, icon, index, useAvatar)
      }
      .justifyContent(FlexAlign.Center)
    }
    .layoutWeight(1)
    .height(54)
    .borderRadius(24)
    .scale({
      x: this.pressedIndex === index ? 0.9 : (this.currentIndex === index ? 1.02 : 1),
      y: this.pressedIndex === index ? 0.9 : (this.currentIndex === index ? 1.02 : 1)
    })
    .animation({ duration: 260, curve: Curve.FastOutSlowIn })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressedIndex = index;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.pressedIndex = -1;
      }
    })
    .onClick(() => this.onTabTap(index))
  }

  @Builder
  normalBar() {
      if (this.bottomGlass) {
        this.liquidGlassBar()
      } else {
        this.normalBar()
      }
    }

  @Builder
  liquidGlassBar() {
    Stack({ alignContent: Alignment.Center }) {
      Row()
        .width('100%')
        .height('100%')
        .borderRadius(34)
        .linearGradient({
          angle: 155,
          colors: [
            ['#66FFFFFF', 0],
            ['#14FFFFFF', 0.38],
            ['#3DFFFFFF', 0.72],
            ['#0DFFFFFF', 1]
          ]
        })
        .hitTestBehavior(HitTestMode.None)

      Row({ space: 4 }) {
        this.glassTabItem($r('app.string.hobo_tab_feed'), $r('sys.symbol.house'), 0, false)
        this.glassTabItem($r('app.string.hobo_tab_discover'), $r('sys.symbol.magnifyingglass'), 1, false)
        this.glassTabItem($r('app.string.hobo_tab_messages'), $r('sys.symbol.bell'), 2, false)
        this.glassTabItem($r('app.string.hobo_tab_profile'), $r('sys.symbol.person'), 3, true)
      }
      .width('100%')
      .height('100%')
      .padding({ left: 6, right: 6, top: 6, bottom: 6 })

      Row()
        .width('72%')
        .height(1)
        .borderRadius(1)
        .backgroundColor('#B3FFFFFF')
        .alignSelf(ItemAlign.Start)
        .margin({ top: 3 })
        .hitTestBehavior(HitTestMode.None)
    }
    .width('92%')
    .height(68)
    .margin({ bottom: 12 + this.safeBottom })
    .borderRadius(34)
    .backgroundColor('#26FFFFFF')
    .backdropBlur(28)
    .border({ width: 1.2, color: '#CCFFFFFF' })
    .shadow({ radius: 26, color: '#40000000', offsetX: 0, offsetY: 10 })
    .clip(true)
    .translate({ y: this.chromeVisible ? 0 : 120 })
    .opacity(this.chromeVisible ? 1 : 0)
    .animation({ duration: 220, curve: Curve.FastOutSlowIn })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Tabs({ barPosition: BarPosition.End, index: this.currentIndex, controller: this.tabsController }) {
        TabContent() {
          Column() {
            HoboFeedPage({ pathStack: this.pathStack })
          }
          .width('100%')
          .height('100%')
        }

        TabContent() {
          Column() {
            HoboDiscoverPage({ pathStack: this.pathStack })
          }
          .width('100%')
          .height('100%')
        }

        TabContent() {
          Column() {
            HoboMessagesPage({ pathStack: this.pathStack })
          }
          .width('100%')
          .height('100%')
        }

        TabContent() {
          Column() {
            HoboMyPage({ pathStack: this.pathStack })
          }
          .width('100%')
          .height('100%')
          .padding({ bottom: 84 })
        }
      }
      .barHeight(0)
      .barMode(BarMode.Fixed)
      .scrollable(false)
      .backgroundColor($r('app.color.hobo_bg'))
      .onChange((index: number) => {
        this.currentIndex = index;
        this.chromeVisible = true;
      })

      Row({ space: 4 }) {
        this.tabItem($r('app.string.hobo_tab_feed'), $r('sys.symbol.house'), 0, false)
        this.tabItem($r('app.string.hobo_tab_discover'), $r('sys.symbol.magnifyingglass'), 1, false)
        this.tabItem($r('app.string.hobo_tab_messages'), $r('sys.symbol.bell'), 2, false)
        this.tabItem($r('app.string.hobo_tab_profile'), $r('sys.symbol.person'), 3, true)
      }
      .width('92%')
      .height(68)
      .margin({ bottom: 12 + this.safeBottom })
      .padding({ left: 6, right: 6, top: 6, bottom: 6 })
      .borderRadius(34)
      .backgroundColor(Color.White)
      .shadow({ radius: 16, color: '#1A000000', offsetX: 0, offsetY: 4 })
      .translate({ y: this.chromeVisible ? 0 : 120 })
      .opacity(this.chromeVisible ? 1 : 0)
      .animation({ duration: 200, curve: Curve.EaseInOut })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }
}
