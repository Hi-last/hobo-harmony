import { HoboSuperTopic } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboTopicRouteParam, HoboSearchRouteParam } from '../../model/HoboRouteParams';
import { BusinessError } from '@kit.BasicServicesKit';
import { HoboStateView } from '../components/HoboStateView';
import { HoboFont, HoboPillChip, HoboRadius, HoboSpace } from '../components/HoboCommon';

@Component
export struct HoboSuperTopicHubPage {
  @State topics: HoboSuperTopic[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State checking: boolean = false;
  @State segment: number = 0;
  @State keyword: string = '';
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  private pathStack: NavPathStack = new NavPathStack();

  private async load(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    try {
      if (this.segment === 0) {
        let items: HoboSuperTopic[] = await HoboRepo.superTopics('100803_-_followsuper', 1);
        if (items.length === 0) {
          items = await HoboRepo.superTopics('100803_-_page_hot_list', 1);
        }
        this.topics = items;
      } else {
        this.topics = await HoboRepo.superTopics('100803_-_page_hot_list', 1);
      }
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.loading = false;
  }

  private switchSegment(segment: number): void {
    if (this.segment === segment) {
      return;
    }
    this.segment = segment;
    this.topics = [];
    this.load();
  }

  private async checkIn(topic: HoboSuperTopic): Promise<void> {
    if (topic.id.length === 0 || this.checking) {
      return;
    }
    this.checking = true;
    try {
      const ok: boolean = await HoboRepo.checkInSuperTopic(topic.id);
      if (ok) {
        topic.checkedIn = true;
        this.topics = this.topics.slice(0);
        this.toast('签到成功：' + topic.name);
      }
    } finally {
      this.checking = false;
    }
  }

  private async checkInAll(): Promise<void> {
    if (this.checking) {
      return;
    }
    this.checking = true;
    let count: number = 0;
    try {
      for (let index = 0; index < this.topics.length; index++) {
        const topic: HoboSuperTopic = this.topics[index];
        if (topic.id.length === 0 || topic.checkedIn) {
          continue;
        }
        const ok: boolean = await HoboRepo.checkInSuperTopic(topic.id);
        if (ok) {
          topic.checkedIn = true;
          count++;
        }
      }
      this.topics = this.topics.slice(0);
      this.toast('已签到 ' + count.toString() + ' 个超话');
    } finally {
      this.checking = false;
    }
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private openTopic(topic: HoboSuperTopic): void {
    const containerId: string = topic.containerId.length > 0
      ? topic.containerId
      : (topic.id.length > 0 ? '100808' + topic.id : '');
    if (containerId.length === 0) {
      this.toast('暂时无法打开这个超话');
      return;
    }
    this.pathStack.pushDestinationByName('HoboSuperTopic', new HoboTopicRouteParam(
      topic.id, topic.name, containerId))
      .catch((error: BusinessError) => {
        this.toast(error.message);
      });
  }

  private searchTopics(): void {
    const value: string = this.keyword.trim();
    if (value.length === 0) {
      return;
    }
    this.pathStack.pushDestinationByName('HoboSearch', new HoboSearchRouteParam(value))
      .catch((error: BusinessError) => {
        this.toast(error.message);
      });
  }

  @Builder
  topBar() {
    Row({ space: 10 }) {
      SymbolGlyph($r('sys.symbol.chevron_left'))
        .fontSize(22)
        .fontColor([$r('app.color.hobo_text')])
        .width(32)
        .height(32)
        .onClick(() => {
          this.pathStack.pop();
        })
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(18)
          .fontColor([$r('app.color.hobo_text_tertiary')])
        TextInput({ placeholder: '搜索超话、粘贴超话链接或 ID', text: this.keyword })
          .layoutWeight(1)
          .height(40)
          .fontSize(HoboFont.SUBTITLE)
          .padding(0)
          .backgroundColor(Color.Transparent)
          .onChange((value: string) => {
            this.keyword = value;
          })
          .onSubmit(() => {
            this.searchTopics();
          })
      }
      .layoutWeight(1)
      .height(42)
      .padding({ left: 14, right: 14 })
      .borderRadius(21)
      .backgroundColor($r('app.color.hobo_surface'))

      SymbolGlyph($r('sys.symbol.arrow_clockwise'))
        .fontSize(22)
        .fontColor([$r('app.color.hobo_text')])
        .width(32)
        .height(32)
        .onClick(() => {
          this.load();
        })
    }
    .width('100%')
    .height(56 + this.safeTop)
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: this.safeTop })
    .alignItems(VerticalAlign.Center)
    .backgroundColor($r('app.color.hobo_top_bar'))
  }

  @Builder
  topicCard(topic: HoboSuperTopic) {
    Row({ space: 12 }) {
      Row({ space: 12 }) {
        Image(topic.cover.length > 0 ? topic.cover : $r('app.media.startIcon'))
          .width(56)
          .height(56)
          .borderRadius(14)
          .objectFit(ImageFit.Cover)
          .backgroundColor($r('app.color.hobo_bg'))
        Column({ space: 4 }) {
          Text(topic.name)
            .fontSize(HoboFont.NAME)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
          Text(topic.description.length > 0 ? 'LV.1 · ' + topic.description : 'LV.1 · 超话')
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_secondary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(VerticalAlign.Center)
      .onClick(() => this.openTopic(topic))

      Row() {
        Text(topic.checkedIn ? '已签到' : '签到')
          .fontSize(HoboFont.SUBTITLE)
          .fontColor(topic.checkedIn ? $r('app.color.hobo_text_secondary') : Color.White)
      }
      .height(32)
      .padding({ left: 14, right: 14 })
      .borderRadius(16)
      .backgroundColor(topic.checkedIn ? $r('app.color.hobo_bg') : this.accent)
      .onClick(() => {
        this.checkIn(topic);
      })
    }
    .width('100%')
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
  }

  build() {
    NavDestination() {
      Column() {
        this.topBar()

        Row({ space: 4 }) {
          HoboPillChip({
            chipLabel: '我的超话',
            isActive: this.segment === 0,
            chipHeight: 34,
            chipPadding: 16,
            keepSurface: true,
            onChipTap: () => {
              this.switchSegment(0);
            }
          })
          HoboPillChip({
            chipLabel: '超话广场',
            isActive: this.segment === 1,
            chipHeight: 34,
            chipPadding: 16,
            keepSurface: true,
            onChipTap: () => {
              this.switchSegment(1);
            }
          })
        }
        .width('100%')
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, bottom: 8 })

        if (this.loading) {
          Column() {
            HoboStateView({ loading: true })
          }
          .layoutWeight(1)
        } else if (this.errorText.length > 0) {
          Column() {
            HoboStateView({
              errorMessage: this.errorText,
              onRetry: () => this.load()
            })
          }
          .layoutWeight(1)
        } else {
          Row({ space: 6 }) {
            Text(this.segment === 0 ? '我关注的超话' : '超话广场')
              .fontSize(HoboFont.BODY)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.hobo_text'))
            Blank()
            if (this.segment === 0) {
              Text(this.checking ? '签到中…' : '一键签到')
                .fontSize(HoboFont.SUBTITLE)
                .fontColor(this.accent)
                .onClick(() => this.checkInAll())
            }
          }
          .width('100%')
          .padding({ left: HoboSpace.PAGE + 4, right: HoboSpace.PAGE + 4, bottom: 8 })

          List({ space: HoboSpace.CARD_GAP }) {
            ForEach(this.topics, (topic: HoboSuperTopic) => {
              ListItem() {
                this.topicCard(topic)
              }
            }, (topic: HoboSuperTopic): string => topic.id + topic.name)
            if (this.topics.length === 0) {
              ListItem() {
                HoboStateView({ emptyText: '还没有关注超话' })
              }
              .height(240)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
          .scrollBar(BarState.Off)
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
      this.load();
    })
  }
}

@Builder
export function HoboSuperTopicHubBuilder(): void {
  HoboSuperTopicHubPage()
}
