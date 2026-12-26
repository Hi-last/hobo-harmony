import { HoboChatMessage } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboSession } from '../../data/HoboSession';
import { HoboChatRouteParam } from '../../model/HoboRouteParams';
import { HoboStateView } from '../components/HoboStateView';
import { HoboAvatar } from '../components/HoboAvatar';
import { HoboFont, HoboRadius, HoboSpace } from '../components/HoboCommon';

@Component
export struct HoboChatPage {
  @State param: HoboChatRouteParam = new HoboChatRouteParam();
  @State messages: HoboChatMessage[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  @State inputText: string = '';
  @State sending: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private pathStack: NavPathStack = new NavPathStack();
  private timer: number = -1;

  private startPolling(): void {
    this.load();
    if (this.timer >= 0) {
      clearInterval(this.timer);
    }
    this.timer = setInterval(() => {
      this.load();
    }, 5000);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private async load(): Promise<void> {
    try {
      const items: HoboChatMessage[] = await HoboRepo.chatList(this.param.uid, this.param.gid, '');
      this.messages = items;
      this.errorText = '';
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.loading = false;
  }

  private async send(): Promise<void> {
    const text: string = this.inputText.trim();
    if (text.length === 0 || this.sending) {
      return;
    }
    this.sending = true;
    try {
      const ok: boolean = await HoboRepo.sendChat(this.param.uid, this.param.gid, text);
      if (ok) {
        this.inputText = '';
        await this.load();
      }
    } finally {
      this.sending = false;
    }
  }

  private mine(message: HoboChatMessage): boolean {
    return message.fromUid === HoboSession.uid() || message.isMine;
  }

  private showTime(index: number): boolean {
    if (index === 0) {
      return true;
    }
    const current: number = Date.parse(this.messages[index].createdAt);
    const previous: number = Date.parse(this.messages[index - 1].createdAt);
    if (isNaN(current) || isNaN(previous)) {
      return false;
    }
    return Math.abs(current - previous) > 5 * 60 * 1000;
  }

  @Builder
  timeDivider(message: HoboChatMessage) {
    Row({ space: 10 }) {
      Divider()
        .color($r('app.color.hobo_border'))
        .strokeWidth(0.5)
        .layoutWeight(1)
      Text(message.createdAt)
        .fontSize(HoboFont.CAPTION)
        .fontColor($r('app.color.hobo_text_tertiary'))
      Divider()
        .color($r('app.color.hobo_border'))
        .strokeWidth(0.5)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }

  @Builder
  chatRow(message: HoboChatMessage, index: number) {
    Column() {
      if (this.showTime(index)) {
        this.timeDivider(message)
      }
      Row({ space: 8 }) {
        if (this.mine(message)) {
          Blank()
        } else {
          HoboAvatar({
            avatarUrl: this.param.avatar,
            sizeValue: 36,
            onOpen: () => {
              return;
            }
          })
        }
        Text(message.text.length > 0 ? message.text : '[图片]')
          .fontSize(HoboFont.COMMENT)
          .fontColor(this.mine(message) ? Color.White : $r('app.color.hobo_text'))
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(HoboRadius.BUBBLE)
          .backgroundColor(this.mine(message) ? this.accent : $r('app.color.hobo_surface'))
          .constraintSize({ maxWidth: '72%' })
        if (!this.mine(message)) {
          Blank()
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .padding({ top: 4, bottom: 4 })
    }
    .width('100%')
  }

  @Builder
  topBar() {
    Row() {
      SymbolGlyph($r('sys.symbol.chevron_left'))
        .fontSize(22)
        .fontColor([$r('app.color.hobo_text')])
        .width(36)
        .height(36)
        .onClick(() => {
          this.pathStack.pop();
        })
      Text(this.param.name.length > 0 ? this.param.name : '私信')
        .fontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.arrow_clockwise'))
        .fontSize(22)
        .fontColor([$r('app.color.hobo_text')])
        .width(36)
        .height(36)
        .onClick(() => {
          this.load();
        })
    }
    .width('100%')
    .height(52)
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE })
    .alignItems(VerticalAlign.Center)
    .backgroundColor($r('app.color.hobo_top_bar'))
  }

  build() {
    NavDestination() {
      Column() {
        this.topBar()

        if (this.loading) {
          Column() {
            HoboStateView({ loading: true })
          }
          .layoutWeight(1)
        } else if (this.errorText.length > 0 && this.messages.length === 0) {
          Column() {
            HoboStateView({
              errorMessage: this.errorText,
              onRetry: () => this.load()
            })
          }
          .layoutWeight(1)
        } else {
          List() {
            ForEach(this.messages, (message: HoboChatMessage, index: number) => {
              ListItem() {
                this.chatRow(message, index)
              }
            }, (message: HoboChatMessage): string => message.id)
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 4 })
          .scrollBar(BarState.Off)
        }

        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.picture'))
            .fontSize(22)
            .fontColor([$r('app.color.hobo_text_secondary')])
          TextInput({ placeholder: '发消息…', text: this.inputText })
            .layoutWeight(1)
            .height(40)
            .fontSize(HoboFont.SUBTITLE)
            .padding({ left: 16, right: 16 })
            .borderRadius(20)
            .backgroundColor($r('app.color.hobo_bg'))
            .onChange((value: string) => {
              this.inputText = value;
            })
            .onSubmit(() => {
              this.send();
            })
          if (this.sending) {
            LoadingProgress()
              .width(22)
              .height(22)
              .color(this.accent)
          } else {
            SymbolGlyph($r('sys.symbol.paperplane'))
              .fontSize(24)
              .fontColor([this.accent])
              .onClick(() => this.send())
          }
        }
        .width('100%')
        .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: 8, bottom: 10 })
        .alignItems(VerticalAlign.Center)
        .backgroundColor($r('app.color.hobo_top_bar'))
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
        this.param = context.pathInfo.param as HoboChatRouteParam;
        this.startPolling();
      }
    })
  }
}

@Builder
export function HoboChatBuilder(): void {
  HoboChatPage()
}
