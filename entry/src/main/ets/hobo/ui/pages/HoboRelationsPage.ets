import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboUser } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboProfileRouteParam, HoboRelationsRouteParam } from '../../model/HoboRouteParams';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboStateView } from '../components/HoboStateView';
import { HoboFont, HoboRadius, HoboSpace, HoboTopBar } from '../components/HoboCommon';

const DOMAIN: number = 0x0119;

@Component
export struct HoboRelationsPage {
  @State param: HoboRelationsRouteParam = new HoboRelationsRouteParam('');
  @State users: HoboUser[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private pathStack: NavPathStack = new NavPathStack();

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
      const users: HoboUser[] = await HoboRepo.relations(this.param.uid, this.param.kind, targetPage);
      if (reset) {
        this.users = users;
      } else {
        this.users = this.users.concat(users);
      }
      this.page = targetPage;
      this.hasMore = users.length > 0;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    } finally {
      this.loading = false;
      this.loadingMore = false;
    }
  }

  private openUser(uid: string): void {
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboRelationsPage', 'open user failed: %{public}s', error.message);
      });
  }

  private titleText(): string {
    const name: string = this.param.name.length > 0 ? this.param.name : 'TA';
    return name + (this.param.kind === 'following' ? ' 的关注' : ' 的粉丝');
  }

  private statsText(user: HoboUser): string {
    return user.followersCount.toString() + ' 粉丝 · ' + user.statusesCount.toString() + ' 微博';
  }

  @Builder
  refreshAction() {
    Text('刷新')
      .fontSize(HoboFont.SUBTITLE)
      .fontColor(this.accent)
      .onClick(() => {
        this.load(true);
      })
  }

  @Builder
  userCard(user: HoboUser) {
    Row({ space: 12 }) {
      HoboAvatar({
        avatarUrl: user.avatar,
        sizeValue: 48,
        onOpen: () => this.openUser(user.id)
      })
      Column({ space: 4 }) {
        Row({ space: 5 }) {
          Text(user.screenName)
            .fontSize(HoboFont.BODY)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 150 })
            .textAlign(TextAlign.Start)
          if (user.gender === 'm') {
            Text('♂')
              .fontSize(10)
              .fontColor(Color.White)
              .width(15)
              .height(15)
              .textAlign(TextAlign.Center)
              .borderRadius(7.5)
              .backgroundColor('#4C8DFF')
          } else if (user.gender === 'f') {
            Text('♀')
              .fontSize(10)
              .fontColor(Color.White)
              .width(15)
              .height(15)
              .textAlign(TextAlign.Center)
              .borderRadius(7.5)
              .backgroundColor('#FF7BA9')
          }
          if (user.verified) {
            Text('V')
              .fontSize(9)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .width(15)
              .height(15)
              .textAlign(TextAlign.Center)
              .borderRadius(7.5)
              .backgroundColor('#5B7CC4')
          }
        }

        if (user.description.length > 0) {
          Text(user.description)
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        Text(this.statsText(user))
          .fontSize(HoboFont.SUBTITLE)
          .fontColor($r('app.color.hobo_text_secondary'))
          .maxLines(1)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
    .onClick(() => this.openUser(user.id))
  }

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: this.titleText(),
          backAction: () => {
            this.pathStack.pop();
          },
          trailingBuilder: () => {
            this.refreshAction();
          }
        })

        if (this.loading) {
          Column() {
            HoboStateView({ loading: true })
          }
          .layoutWeight(1)
        } else if (this.errorText.length > 0 && this.users.length === 0) {
          Column() {
            HoboStateView({
              errorMessage: this.errorText,
              onRetry: () => this.load(true)
            })
          }
          .layoutWeight(1)
        } else {
          List({ space: HoboSpace.CARD_GAP }) {
            ForEach(this.users, (user: HoboUser) => {
              ListItem() {
                this.userCard(user)
              }
            }, (user: HoboUser): string => user.id)
            if (this.users.length === 0) {
              ListItem() {
                HoboStateView({
                  emptyText: this.param.kind === 'following' ? '还没有关注的人' : '还没有粉丝'
                })
              }
              .height(240)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 8 })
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
      .backgroundColor($r('app.color.hobo_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboRelationsRouteParam;
        this.load(true);
      }
    })
  }
}

@Builder
export function HoboRelationsBuilder(): void {
  HoboRelationsPage()
}
