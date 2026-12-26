import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboMessage } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboProfileRouteParam } from '../../model/HoboRouteParams';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboStateView } from '../components/HoboStateView';

const DOMAIN: number = 0x0118;

@Component
export struct HoboNotificationsPage {
  @State tab: number = 0;
  @State items: HoboMessage[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();
  private paths: string[] = ['/message/cmt', '/message/attitude'];

  aboutToAppear(): void {
    this.load(true);
  }

  private async load(reset: boolean): Promise<void> {
    if (this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    if (reset) {
      this.page = 1;
      this.hasMore = true;
      this.loading = true;
      this.errorText = '';
    }
    const targetPage: number = reset ? 1 : this.page + 1;
    try {
      const items: HoboMessage[] = await HoboRepo.messages(this.paths[this.tab], targetPage);
      if (reset) {
        this.items = items;
      } else {
        this.items = this.items.concat(items);
      }
      this.page = targetPage;
      this.hasMore = items.length > 0;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
  }

  private switchTab(tab: number): void {
    if (this.tab === tab) {
      return;
    }
    this.tab = tab;
    this.items = [];
    this.load(true);
  }

  private openUser(uid: string): void {
    if (uid.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboNotificationsPage', 'open user failed: %{public}s', error.message);
      });
  }

  @Builder
  tabChip(index: number, label: string) {
    Text(label)
      .fontSize(13)
      .fontColor(this.tab === index ? Color.White : $r('app.color.hobo_text_secondary'))
      .textAlign(TextAlign.Center)
      .height(34)
      .borderRadius(17)
      .backgroundColor(this.tab === index ? $r('app.color.hobo_accent') : $r('app.color.hobo_surface'))
      .layoutWeight(1)
      .onClick(() => this.switchTab(index))
  }

  build() {
    NavDestination() {
      Column() {
        Row({ space: 8 }) {
          this.tabChip(0, '收到的评论')
          this.tabChip(1, '收到的赞')
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 8 })

        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.errorText.length > 0) {
          HoboStateView({
            errorMessage: this.errorText,
            onRetry: () => this.load(true)
          })
        } else {
          List({ space: 0 }) {
            ForEach(this.items, (message: HoboMessage) => {
              ListItem() {
                Row({ space: 10 }) {
                  HoboAvatar({
                    avatarUrl: message.user.avatar,
                    sizeValue: 42,
                    onOpen: () => this.openUser(message.user.id)
                  })
                  Column({ space: 3 }) {
                    Row({ space: 6 }) {
                      Text(message.user.screenName)
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.hobo_text'))
                      Text(HoboFormat.relativeTime(message.createdAt))
                        .fontSize(10)
                        .fontColor($r('app.color.hobo_text_tertiary'))
                    }
                    Text(message.text.length > 0 ? message.text : '赞了你的微博')
                      .fontSize(13)
                      .fontColor($r('app.color.hobo_text_secondary'))
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 10, bottom: 10 })
                .onClick(() => this.openUser(message.user.id))
              }
            }, (message: HoboMessage): string => message.id)
            if (this.items.length === 0) {
              ListItem() {
                HoboStateView({ emptyText: '暂时没有通知' })
              }
              .height(220)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .onReachEnd(() => {
            if (this.hasMore && !this.loadingMore) {
              this.load(false);
            }
          })
        }
      }
      .width('100%')
      .height('100%')
    }
    .title('通知中心')
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}

@Builder
export function HoboNotificationsBuilder(): void {
  HoboNotificationsPage()
}
