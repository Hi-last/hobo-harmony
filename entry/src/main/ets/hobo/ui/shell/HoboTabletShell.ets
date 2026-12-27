import { HoboSplitDetailView } from '../components/HoboSplitDetailView';
import { HoboDiscoverPage } from '../pages/HoboDiscoverPage';
import { HoboFeedPage } from '../pages/HoboFeedPage';
import { HoboMessagesPage } from '../pages/HoboMessagesPage';
import { HoboMyPage } from '../pages/HoboMyPage';

@Component
export struct HoboTabletShell {
  onStackReady: (stack: NavPathStack) => void = () => {
    return;
  };
  @StorageLink('hoboShellIndex') railIndex: number = 0;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageLink('hoboWaterfallMode') @Watch('onWaterfallChanged') waterfallMode: boolean = false;
  @StorageLink('hoboTabletDetailId') selectedStatusId: string = '';
  @StorageProp('hoboAvatar') avatar: string = '';
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  private rightStack: NavPathStack = new NavPathStack();
  private tabsController: TabsController = new TabsController();

  aboutToAppear(): void {
    this.onStackReady(this.rightStack);
  }

  private selectRail(index: number): void {
    this.railIndex = index;
    AppStorage.setOrCreate('hoboTabletDetailId', '');
    this.tabsController.changeIndex(index);
  }

  onWaterfallChanged(): void {
    if (!this.waterfallMode) {
      AppStorage.setOrCreate('hoboTabletDetailId', '');
    }
  }

  private selectStatus(id: string): void {
    AppStorage.setOrCreate('hoboTabletDetailId', id);
  }

  @Builder
  railItem(icon: Resource, index: number) {
    Column() {
      SymbolGlyph(icon)
        .fontSize(22)
        .fontColor([this.railIndex === index ? this.accent : $r('app.color.hobo_text_secondary')])
    }
    .width(44)
    .height(44)
    .borderRadius(12)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.railIndex === index ? $r('app.color.hobo_surface') : Color.Transparent)
    .onClick(() => this.selectRail(index))
  }

  @Builder
  railAvatar() {
    Column() {
      if (this.avatar.length > 0) {
        Image(this.avatar)
          .width(28)
          .height(28)
          .borderRadius(14)
          .objectFit(ImageFit.Cover)
      } else {
        SymbolGlyph($r('sys.symbol.person'))
          .fontSize(22)
          .fontColor([this.railIndex === 3 ? this.accent : $r('app.color.hobo_text_secondary')])
      }
    }
    .width(44)
    .height(44)
    .borderRadius(12)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.railIndex === 3 ? $r('app.color.hobo_surface') : Color.Transparent)
    .onClick(() => this.selectRail(3))
  }

  @Builder
  rail() {
    Column({ space: 8 }) {
      this.railItem($r('sys.symbol.house'), 0)
      this.railItem($r('sys.symbol.compass'), 1)
      this.railItem($r('sys.symbol.ellipsis_message'), 2)
      this.railAvatar()
    }
    .width('100%')
    .height('100%')
    .padding({ top: 16 + this.safeTop })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  middle() {
    Tabs({ barPosition: BarPosition.End, index: this.railIndex, controller: this.tabsController }) {
      TabContent() {
        Column() {
          HoboFeedPage({
            pathStack: this.rightStack,
            useSplitDetail: this.waterfallMode,
            onSelectStatus: (id: string) => {
              this.selectStatus(id);
            }
          })
        }
        .width('100%')
        .height('100%')
      }

      TabContent() {
        Column() {
          HoboDiscoverPage({ pathStack: this.rightStack })
        }
        .width('100%')
        .height('100%')
      }

      TabContent() {
        Column() {
          HoboMessagesPage({ pathStack: this.rightStack })
        }
        .width('100%')
        .height('100%')
      }

      TabContent() {
        Column() {
          HoboMyPage({ pathStack: this.rightStack })
        }
        .width('100%')
        .height('100%')
      }
    }
    .barHeight(0)
    .barMode(BarMode.Fixed)
    .scrollable(false)
    .backgroundColor($r('app.color.hobo_bg'))
    .onChange((index: number) => {
      this.railIndex = index;
    })
  }

  build() {
    Row() {
      Column() {
        this.rail()
      }
      .width(64)
      .height('100%')
      .backgroundColor($r('app.color.hobo_top_bar'))

      Column()
        .width(1)
        .height('100%')
        .backgroundColor($r('app.color.hobo_divider'))

      if (this.waterfallMode) {
        Column() {
          Navigation(this.rightStack) {
            Stack() {
              this.middle()
              if (this.selectedStatusId.length > 0) {
                Column() {
                  HoboSplitDetailView({
                    statusId: this.selectedStatusId,
                    pathStack: this.rightStack,
                    onBack: () => {
                      AppStorage.setOrCreate('hoboTabletDetailId', '');
                    }
                  })
                }
                .width('100%')
                .height('100%')
                .backgroundColor($r('app.color.hobo_bg'))
              }
            }
            .width('100%')
            .height('100%')
            .backgroundColor($r('app.color.hobo_bg'))
          }
          .hideTitleBar(true)
          .mode(NavigationMode.Stack)
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.hobo_bg'))
        }
        .layoutWeight(1)
        .height('100%')
        .clip(true)
        .backgroundColor($r('app.color.hobo_bg'))
      } else {
        Column() {
          this.middle()
        }
        .width('42%')
        .height('100%')
        .backgroundColor($r('app.color.hobo_bg'))

        Column()
          .width(1)
          .height('100%')
          .backgroundColor($r('app.color.hobo_divider'))

        Column() {
          Navigation(this.rightStack) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.house'))
                .fontSize(46)
                .fontColor([$r('app.color.hobo_text_tertiary')])
              Text('点左边任意一条看详情')
                .fontSize(14)
                .fontColor($r('app.color.hobo_text_secondary'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .backgroundColor($r('app.color.hobo_bg'))
          }
          .hideTitleBar(true)
          .mode(NavigationMode.Stack)
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.hobo_bg'))
        }
        .layoutWeight(1)
        .height('100%')
        .clip(true)
        .backgroundColor($r('app.color.hobo_bg'))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }
}
