import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboMessage, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboChatRouteParam, HoboEmptyRouteParam, HoboImageViewerRouteParam, HoboProfileRouteParam,
  HoboStatusRouteParam } from '../../model/HoboRouteParams';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';
import { HoboFont, HoboPillChip, HoboRadius, HoboSpace } from '../components/HoboCommon';

const DOMAIN: number = 0x0116;
const MESSAGE_OFFSETS: Map<string, number> = new Map<string, number>();

@Component
export struct HoboMessagesPage {
  pathStack: NavPathStack = new NavPathStack();
  @StorageLink('hoboMsgTab') tab: number = 0;
  @StorageLink('hoboMsgSubTab') subTab: number = 0;
  @State messages: HoboMessage[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageLink('hoboChromeVisible') chromeVisible: boolean = true;
  @StorageLink('hoboAutoHideBars') autoHideBars: boolean = true;
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  @StorageProp('hoboSafeBottom') safeBottom: number = 0;
  @State slideX: number = 0;
  @State slideAlpha: number = 1;
  private labels: string[] = ['@我', '评论', '赞', '私信'];
  private subLabels: string[] = ['微博', '评论'];
  private paths: string[] = ['/message/mentionsAt', '/message/mentionsCmt', '/message/attitude',
    '/message/msglist'];
  private swipeAt: number = 0;
  private msgScroller: Scroller = new Scroller();
  private offsetTimer: number = -1;
  private slideTimer: number = -1;

  aboutToAppear(): void {
    this.chromeVisible = true;
    if (this.tab < 0 || this.tab > 3) {
      this.tab = 0;
    }
    if (this.subTab < 0 || this.subTab > 1) {
      this.subTab = 0;
    }
    this.load(true);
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

  private offsetKey(): string {
    return this.tab.toString() + '|' + this.subTab.toString();
  }

  private rememberOffset(): void {
    const offset: number = this.msgScroller.currentOffset().yOffset;
    if (offset > 0) {
      MESSAGE_OFFSETS.set(this.offsetKey(), offset);
    } else {
      MESSAGE_OFFSETS.delete(this.offsetKey());
    }
  }

  private restoreOffset(delay: number): void {
    const saved: number = MESSAGE_OFFSETS.get(this.offsetKey()) ?? 0;
    if (saved <= 0) {
      return;
    }
    if (this.offsetTimer >= 0) {
      clearTimeout(this.offsetTimer);
    }
    this.offsetTimer = setTimeout(() => {
      this.offsetTimer = -1;
      try {
        this.msgScroller.scrollTo({
          xOffset: 0,
          yOffset: saved,
          animation: { duration: 0, curve: Curve.Linear }
        });
      } catch (error) {
        hilog.warn(DOMAIN, 'HoboMessagesPage', 'restore offset failed');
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

  private currentPath(): string {
    if (this.tab === 0) {
      return this.subTab === 0 ? this.paths[0] : this.paths[1];
    }
    return this.paths[this.tab];
  }

  private async load(reset: boolean): Promise<void> {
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
      const items: HoboMessage[] = await HoboRepo.messages(this.currentPath(), targetPage);
      if (reset) {
        this.messages = items;
      } else {
        this.messages = this.messages.concat(items);
      }
      this.page = targetPage;
      this.hasMore = items.length > 0;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
    if (reset) {
      this.restoreOffset(150);
    }
  }

  private switchTab(tab: number): void {
    if (this.tab === tab) {
      return;
    }
    this.rememberOffset();
    this.tab = tab;
    this.subTab = 0;
    this.messages = [];
    this.load(true);
    this.restoreOffset(180);
  }

  private switchSubTab(tab: number): void {
    if (this.subTab === tab) {
      return;
    }
    this.rememberOffset();
    this.subTab = tab;
    this.messages = [];
    this.load(true);
    this.restoreOffset(180);
  }

  private settleSlide(): void {
    this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.slideX = 0;
      this.slideAlpha = 1;
    });
  }

  private shiftTab(step: number): void {
    const next: number = this.tab + step;
    if (next < 0 || next >= this.labels.length) {
      this.settleSlide();
      return;
    }
    this.getUIContext().animateTo({ duration: 150, curve: Curve.EaseIn }, () => {
      this.slideX = step > 0 ? -90 : 90;
      this.slideAlpha = 0.2;
    });
    if (this.slideTimer >= 0) {
      clearTimeout(this.slideTimer);
    }
    this.slideTimer = setTimeout(() => {
      this.slideTimer = -1;
      this.switchTab(next);
      this.slideX = step > 0 ? 90 : -90;
      this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
        this.slideX = 0;
        this.slideAlpha = 1;
      });
    }, 150);
  }

  private openMessage(message: HoboMessage): void {
    if (this.isSwiping()) {
      return;
    }
    if (this.tab === 3) {
      this.pathStack.pushDestinationByName('HoboChat', new HoboChatRouteParam(
        message.user.id, message.gid, message.user.screenName, message.user.avatar))
        .catch((error: BusinessError) => {
          hilog.warn(DOMAIN, 'HoboMessagesPage', 'open chat failed: %{public}s', error.message);
        });
      return;
    }
    const status = message.status;
    if (status !== null && status.id.length > 0) {
      this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(status.id))
        .catch((error: BusinessError) => {
          hilog.warn(DOMAIN, 'HoboMessagesPage', 'open status failed: %{public}s', error.message);
        });
      return;
    }
    if (message.user.id.length > 0) {
      this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(message.user.id))
        .catch((error: BusinessError) => {
          hilog.warn(DOMAIN, 'HoboMessagesPage', 'open user failed: %{public}s', error.message);
        });
    }
  }

  private openUserOf(message: HoboMessage): void {
    if (this.isSwiping()) {
      return;
    }
    if (message.user.id.length > 0) {
      this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(message.user.id))
        .catch((error: BusinessError) => {
          hilog.warn(DOMAIN, 'HoboMessagesPage', 'open user failed: %{public}s', error.message);
        });
    }
  }

  private openNotifications(): void {
    this.pathStack.pushDestinationByName('HoboNotifications', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboMessagesPage', 'open notifications failed: %{public}s', error.message);
      });
  }

  @Builder
  segmentBar() {
    Row({ space: 10 }) {
      Row({ space: 4 }) {
        ForEach(this.labels, (label: string, index: number) => {
          HoboPillChip({
            chipLabel: label,
            isActive: this.tab === index,
            chipHeight: 34,
            chipPadding: 14,
            keepSurface: true,
            onChipTap: () => {
              this.switchTab(index);
            }
          })
        }, (label: string, index: number): string => label + index.toString() +
          (this.tab === index ? '1' : '0'))
      }
      .padding(5)
      .borderRadius(24)
      .backgroundColor($r('app.color.hobo_surface'))

      Blank()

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
        this.load(true);
      })
    }
    .width('100%')
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 8 + this.safeTop, bottom: 10 })
  }

  @Builder
  subSegmentBar() {
    Row() {
      Row({ space: 2 }) {
        ForEach(this.subLabels, (label: string, index: number) => {
          Text(label)
            .fontSize(HoboFont.SUBTITLE)
            .fontWeight(this.subTab === index ? FontWeight.Bold : FontWeight.Regular)
            .fontColor(this.subTab === index ? Color.White : $r('app.color.hobo_text'))
            .height(30)
            .padding({ left: 22, right: 22 })
            .textAlign(TextAlign.Center)
            .borderRadius(17)
            .backgroundColor(this.subTab === index ? this.accent : Color.Transparent)
            .onClick(() => {
              this.switchSubTab(index);
            })
        }, (label: string, index: number): string => label + index.toString())
      }
      .padding(3)
      .borderRadius(20)
      .backgroundColor($r('app.color.hobo_surface'))
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, bottom: 10 })
  }

  @Builder
  feedCard(message: HoboMessage) {
    if (message.status !== null) {
      HoboStatusCard({
        status: message.status,
        textOverride: message.text,
        onOpenStatus: () => {
          this.openMessage(message);
        },
        onOpenUser: () => {
          this.openUserOf(message);
        },
        onOpenRetweeted: () => {
          const status: HoboStatus | null = message.status;
          if (status !== null && status.retweeted !== null) {
            this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(status.retweeted.id))
              .catch((error: BusinessError) => {
                hilog.warn(DOMAIN, 'HoboMessagesPage', 'open retweeted failed: %{public}s', error.message);
              });
          }
        },
        onOpenRetweetedUser: () => {
          const status: HoboStatus | null = message.status;
          if (status !== null && status.retweeted !== null && status.retweeted.user.id.length > 0) {
            this.pathStack.pushDestinationByName('HoboProfile',
              new HoboProfileRouteParam(status.retweeted.user.id))
              .catch((error: BusinessError) => {
                hilog.warn(DOMAIN, 'HoboMessagesPage', 'open retweeted user failed: %{public}s', error.message);
              });
          }
        },
        onOpenRetweetedImage: (index: number) => {
          const status: HoboStatus | null = message.status;
          if (status !== null && status.retweeted !== null) {
            const retweeted: HoboStatus = status.retweeted;
            const urls: string[] = [];
            for (let i = 0; i < retweeted.pics.length; i++) {
              urls.push(retweeted.pics[i].large.length > 0 ? retweeted.pics[i].large : retweeted.pics[i].url);
            }
            this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
              .catch((error: BusinessError) => {
                hilog.warn(DOMAIN, 'HoboMessagesPage', 'open retweeted image failed: %{public}s', error.message);
              });
          }
        },
        onOpenRetweetedVideo: () => {
          const status: HoboStatus | null = message.status;
          if (status !== null && status.retweeted !== null) {
            this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(status.retweeted.id))
              .catch((error: BusinessError) => {
                hilog.warn(DOMAIN, 'HoboMessagesPage', 'open retweeted video failed: %{public}s', error.message);
              });
          }
        }
      })
    }
  }

  @Builder
  messageCard(message: HoboMessage) {
    Row({ space: 12 }) {
      HoboAvatar({
        avatarUrl: message.user.avatar,
        sizeValue: 48,
        onOpen: () => this.openMessage(message)
      })
      Column({ space: 5 }) {
        Row({ space: 6 }) {
          Text(message.user.screenName)
            .fontSize(HoboFont.BODY)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text(HoboFormat.relativeTime(message.createdAt))
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_tertiary'))
        }
        .width('100%')

        Text(message.text.length > 0 ? message.text : '发来一条消息')
          .fontSize(HoboFont.SUBTITLE)
          .fontColor($r('app.color.hobo_text_secondary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (message.unread) {
        Text('')
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.accent)
      }
    }
    .width('100%')
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
    .onClick(() => this.openMessage(message))
  }

  build() {
    Column() {
      if (this.chromeVisible) {
        Column() {
          this.segmentBar()
          if (this.tab === 0) {
            this.subSegmentBar()
          }
        }
        .width('100%')
      }

      Column() {
        if (this.loading) {
          Column() {
            HoboStateView({ loading: true })
          }
          .layoutWeight(1)
        } else if (this.errorText.length > 0) {
          Column() {
            HoboStateView({
              errorMessage: this.errorText,
              onRetry: () => this.load(true)
            })
          }
          .layoutWeight(1)
        } else {
          List({ space: HoboSpace.CARD_GAP, scroller: this.msgScroller }) {
            ForEach(this.messages, (message: HoboMessage) => {
              ListItem() {
                if (this.tab === 3) {
                  this.messageCard(message)
                } else {
                  this.feedCard(message)
                }
              }
            }, (message: HoboMessage): string => message.id)
            if (this.messages.length === 0) {
              ListItem() {
                HoboStateView({ emptyText: '暂时没有消息' })
              }
              .height(220)
            }
            if (this.loadingMore && this.messages.length > 0) {
              ListItem() {
                Row({ space: 8 }) {
                  LoadingProgress()
                    .width(20)
                    .height(20)
                    .color($r('app.color.hobo_text_secondary'))
                  Text($r('app.string.hobo_loading'))
                    .fontSize(HoboFont.META)
                    .fontColor($r('app.color.hobo_text_secondary'))
                }
                .width('100%')
                .height(44)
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
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
          .scrollBar(BarState.Off)
          .onAppear(() => {
            this.restoreOffset(100);
          })
          .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
            this.rememberOffset();
            this.handleScroll(scrollOffset, scrollState);
          })
          .onReachEnd(() => {
            if (this.hasMore && !this.loadingMore) {
              this.load(false);
            }
          })
        }
      }
      .width('100%')
      .layoutWeight(1)
      .translate({ x: this.slideX })
      .opacity(this.slideAlpha)
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .backgroundColor($r('app.color.hobo_bg'))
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
  }
}
