import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboHotItem } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboStore } from '../../data/HoboStore';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboEmptyRouteParam, HoboLoginRouteParam, HoboSearchRouteParam } from '../../model/HoboRouteParams';
import { HoboStateView } from '../components/HoboStateView';
import { HoboFont, HoboPillChip, HoboRadius, HoboSpace } from '../components/HoboCommon';

const DOMAIN: number = 0x0114;

@Component
export struct HoboDiscoverPage {
  pathStack: NavPathStack = new NavPathStack();
  @State keyword: string = '';
  @State board: number = 1;
  @State hotItems: HoboHotItem[] = [];
  @State history: string[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageLink('hoboChromeVisible') chromeVisible: boolean = true;
  @StorageLink('hoboAutoHideBars') autoHideBars: boolean = true;
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  @StorageProp('hoboSafeBottom') safeBottom: number = 0;
  private boards: number[] = [1, 2, 3, 4, 5];
  private swipeAt: number = 0;

  aboutToAppear(): void {
    this.chromeVisible = true;
    this.loadHot();
    this.loadHistory();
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

  private async loadHistory(): Promise<void> {
    this.history = await HoboStore.getSearchHistory();
  }

  private async loadHot(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    try {
      this.hotItems = await HoboRepo.hot(this.board);
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.loading = false;
  }

  private boardLabel(board: number): string {
    if (board === 1) {
      return '全部热搜';
    }
    if (board === 2) {
      return '文娱';
    }
    if (board === 3) {
      return '社会';
    }
    if (board === 4) {
      return '生活';
    }
    return '个性化';
  }

  private switchBoard(board: number): void {
    if (this.board === board) {
      return;
    }
    this.board = board;
    this.loadHot();
  }

  private shiftBoard(step: number): void {
    const next: number = this.board + step;
    if (next >= 1 && next <= 5) {
      this.switchBoard(next);
    }
  }

  private async search(keyword: string): Promise<void> {
    if (this.isSwiping()) {
      return;
    }
    const value: string = keyword.trim();
    if (value.length === 0) {
      return;
    }
    await HoboStore.addSearchHistory(value);
    this.loadHistory();
    this.pathStack.pushDestinationByName('HoboSearch', new HoboSearchRouteParam(value))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboDiscoverPage', 'open search failed: %{public}s', error.message);
      });
  }

  private openLogin(): void {
    this.pathStack.pushDestinationByName('HoboLogin', new HoboLoginRouteParam(false))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboDiscoverPage', 'open login failed: %{public}s', error.message);
      });
  }

  private openSuperTopics(): void {
    this.pathStack.pushDestinationByName('HoboSuperTopicHub', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboDiscoverPage', 'open super topic failed: %{public}s', error.message);
      });
  }

  @Builder
  searchBar() {
    Row({ space: 8 }) {
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(18)
        .fontColor([$r('app.color.hobo_text_tertiary')])
      TextInput({ placeholder: '搜索微博、用户、话题', text: this.keyword })
        .layoutWeight(1)
        .height(40)
        .fontSize(HoboFont.SUBTITLE)
        .padding(0)
        .backgroundColor(Color.Transparent)
        .onChange((value: string) => {
          this.keyword = value;
        })
        .onSubmit(() => {
          this.search(this.keyword);
        })
    }
    .width('100%')
    .height(44)
    .padding({ left: 16, right: 16 })
    .borderRadius(22)
    .backgroundColor($r('app.color.hobo_surface'))
  }

  @Builder
  hotCardRow(item: HoboHotItem, index: number) {
    Row({ space: 10 }) {
      Text((index + 1).toString() + '.')
        .fontSize(HoboFont.BODY)
        .fontWeight(index < 3 ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(index < 3 ? $r('app.color.hobo_danger') : $r('app.color.hobo_text_tertiary'))
        .width(28)
        .textAlign(TextAlign.End)
      Column({ space: 3 }) {
        Text(item.word)
          .fontSize(HoboFont.BODY)
          .fontColor($r('app.color.hobo_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        if (item.description.length > 0) {
          Text(item.description)
            .fontSize(HoboFont.META)
            .fontColor($r('app.color.hobo_text_tertiary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      if (item.num > 0) {
        Text(HoboFormat.compactNumber(item.num))
          .fontSize(HoboFont.META)
          .fontColor($r('app.color.hobo_text_tertiary'))
      }
    }
    .width('100%')
    .constraintSize({ minHeight: 52 })
    .padding({ left: HoboSpace.CARD_PAD, right: HoboSpace.CARD_PAD, top: 10, bottom: 10 })
    .onClick(() => {
      this.search(item.word);
    })
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Row() {
          this.searchBar()
        }
        .layoutWeight(1)

        Row() {
          SymbolGlyph($r('sys.symbol.arrow_clockwise'))
            .fontSize(22)
            .fontColor([$r('app.color.hobo_text')])
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.hobo_surface'))
        .onClick(() => {
          this.loadHot();
        })
      }
      .width('100%')
      .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 8 + this.safeTop, bottom: 8 })

      Row({ space: 8 }) {
        Row({ space: 6 }) {
          Text('热搜榜')
            .fontSize(HoboFont.SUBTITLE)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.hobo_text'))
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(14)
            .fontColor([$r('app.color.hobo_text_secondary')])
        }
        .height(34)
        .padding({ left: 14, right: 12 })
        .borderRadius(17)
        .backgroundColor($r('app.color.hobo_surface'))
        .margin({ right: 4 })

        Row({ space: 4 }) {
          Text('超话')
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text'))
        }
        .height(34)
        .padding({ left: 14, right: 14 })
        .borderRadius(17)
        .backgroundColor($r('app.color.hobo_surface'))
        .onClick(() => this.openSuperTopics())
      }
      .width('100%')
      .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, bottom: 8 })

      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.boards, (board: number) => {
            HoboPillChip({
              chipLabel: this.boardLabel(board),
              isActive: this.board === board,
              chipHeight: 34,
              chipPadding: 16,
              keepSurface: true,
              onChipTap: () => {
                this.switchBoard(board);
              }
            })
          }, (board: number): string => board.toString() + (this.board === board ? '1' : '0'))
        }
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .padding({ bottom: 8 })

      if (this.history.length > 0) {
        Column({ space: 6 }) {
          Row() {
            Text('搜索历史')
              .fontSize(HoboFont.META)
              .fontColor($r('app.color.hobo_text_secondary'))
            Blank()
            Text('清空')
              .fontSize(HoboFont.META)
              .fontColor($r('app.color.hobo_text_tertiary'))
              .onClick(async () => {
                await HoboStore.clearSearchHistory();
                this.history = [];
              })
          }
          .width('100%')

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.history, (item: string) => {
              Text(item)
                .fontSize(HoboFont.META)
                .fontColor($r('app.color.hobo_text_secondary'))
                .height(30)
                .padding({ left: 12, right: 12 })
                .borderRadius(15)
                .backgroundColor($r('app.color.hobo_surface'))
                .margin({ right: 6, bottom: 6 })
                .onClick(() => {
                  this.keyword = item;
                  this.search(item);
                })
            }, (item: string): string => item)
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, bottom: 6 })
      }

      if (this.loading) {
        Column() {
          HoboStateView({ loading: true })
        }
        .layoutWeight(1)
      } else if (this.errorText.length > 0) {
        Column() {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.loadHot()
          })
        }
        .layoutWeight(1)
      } else {
        List() {
          ForEach(this.hotItems, (item: HoboHotItem, index: number) => {
            ListItem() {
              this.hotCardRow(item, index)
            }
          }, (item: HoboHotItem, index: number): string => item.word + index.toString())
          if (this.hotItems.length === 0) {
            ListItem() {
              Column({ space: 12 }) {
                Text('暂时没有拿到热榜')
                  .fontSize(HoboFont.SUBTITLE)
                  .fontColor($r('app.color.hobo_text_secondary'))
                Text('去登录')
                  .fontSize(HoboFont.SUBTITLE)
                  .fontColor(Color.White)
                  .height(36)
                  .padding({ left: 20, right: 20 })
                  .borderRadius(18)
                  .backgroundColor(this.accent)
                  .onClick(() => this.openLogin())
              }
              .width('100%')
              .height(220)
              .justifyContent(FlexAlign.Center)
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
        .margin({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
        .borderRadius(HoboRadius.CARD)
        .backgroundColor($r('app.color.hobo_surface'))
        .scrollBar(BarState.Off)
        .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
          this.handleScroll(scrollOffset, scrollState);
        })
      }
    }
    .width('100%')
    .height('100%')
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
          this.shiftBoard(1);
        } else if (event.offsetX >= 40) {
          this.shiftBoard(-1);
        }
      }))
  }
}
