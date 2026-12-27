export class HoboRadius {
  static readonly CARD: number = 20;
  static readonly BLOCK: number = 14;
  static readonly MEDIA: number = 14;
  static readonly BUBBLE: number = 16;
  static readonly PREVIEW: number = 16;
}

export class HoboSpace {
  static readonly PAGE: number = 16;
  static readonly CARD_GAP: number = 14;
  static readonly CARD_PAD: number = 16;
  static readonly GROUP_TITLE: number = 20;
}

export class HoboFont {
  static readonly NAME: number = 17;
  static readonly BODY: number = 17;
  static readonly COMMENT: number = 17;
  static readonly COMMENT_NAME: number = 16;
  static readonly META: number = 12;
  static readonly CHIP: number = 16;
  static readonly SECTION: number = 18;
  static readonly SUBTITLE: number = 14;
  static readonly CAPTION: number = 12;
}

export class HoboBar {
  static readonly HEIGHT: number = 52;
  static readonly ICON: number = 20;
}

@Component
export struct HoboPillChip {
  chipLabel: ResourceStr = '';
  isActive: boolean = false;
  chipHeight: number = 32;
  chipPadding: number = 20;
  keepSurface: boolean = false;
  onChipTap: () => void = () => {
  };
  @StorageLink('hoboAccentColor') accentColor: string = '#FF8200';

  private chipBg(): ResourceColor {
    if (this.isActive) {
      return this.accentColor;
    }
    if (this.keepSurface) {
      return $r('app.color.hobo_surface');
    }
    return Color.Transparent;
  }

  build() {
    Text(this.chipLabel)
      .fontSize(HoboFont.CHIP)
      .fontWeight(this.isActive ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.isActive ? Color.White : $r('app.color.hobo_text'))
      .height(this.chipHeight)
      .padding({ left: this.chipPadding, right: this.chipPadding })
      .borderRadius(this.chipHeight / 2)
      .backgroundColor(this.chipBg())
      .textAlign(TextAlign.Center)
      .onClick(() => this.onChipTap())
  }
}

@Component
export struct HoboSectionHeader {
  sectionText: string = '';

  build() {
    Text(this.sectionText)
      .fontSize(HoboFont.SUBTITLE)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.hobo_text_secondary'))
      .width('100%')
      .padding({ left: HoboSpace.GROUP_TITLE, right: HoboSpace.GROUP_TITLE, top: 18, bottom: 8 })
  }
}

@Component
export struct HoboGroupCard {
  @BuilderParam cardContent: () => void;
  horizontalMargin: number = 0;

  build() {
    Column() {
      Column() {
        this.cardContent()
      }
      .width('100%')
      .borderRadius(HoboRadius.CARD)
      .backgroundColor($r('app.color.hobo_surface'))
      .clip(true)
    }
    .width('100%')
    .padding({ left: this.horizontalMargin, right: this.horizontalMargin })
  }
}

@Component
export struct HoboSettingRow {
  rowIcon: Resource = $r('sys.symbol.circle');
  rowTitle: string = '';
  rowSubtitle: string = '';
  showIcon: boolean = true;
  showChevron: boolean = true;
  showSwitch: boolean = false;
  isDanger: boolean = false;
  showDivider: boolean = true;
  dividerIndent: number = 48;
  @Prop switchOn: boolean = false;
  onRowTap: () => void = () => {
  };
  onSwitchChange: (isOn: boolean) => void = () => {
  };
  @StorageLink('hoboAccentColor') accentColor: string = '#FF8200';

  private titleColor(): ResourceColor {
    if (this.isDanger) {
      return $r('app.color.hobo_danger');
    }
    return $r('app.color.hobo_text');
  }

  private iconColor(): ResourceColor {
    if (this.isDanger) {
      return $r('app.color.hobo_danger');
    }
    return this.accentColor;
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        if (this.showIcon) {
          SymbolGlyph(this.rowIcon)
            .fontSize(HoboBar.ICON)
            .fontColor([this.iconColor()])
            .width(26)
        }
        Column({ space: 3 }) {
          Text(this.rowTitle)
            .fontSize(HoboFont.BODY)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.titleColor())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
          if (this.rowSubtitle.length > 0) {
            Text(this.rowSubtitle)
              .fontSize(HoboFont.SUBTITLE)
              .fontColor($r('app.color.hobo_text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
              .textAlign(TextAlign.Start)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (this.showSwitch) {
          Toggle({ type: ToggleType.Switch, isOn: this.switchOn })
            .selectedColor(this.accentColor)
            .onChange((isOn: boolean) => this.onSwitchChange(isOn))
        } else if (this.showChevron) {
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(18)
            .fontColor([$r('app.color.hobo_text_tertiary')])
        }
      }
      .width('100%')
      .constraintSize({ minHeight: 60 })
      .padding({ left: HoboSpace.CARD_PAD, right: HoboSpace.CARD_PAD, top: 12, bottom: 12 })
      .alignItems(VerticalAlign.Center)
      .onClick(() => this.onRowTap())

      if (this.showDivider) {
        Divider()
          .color($r('app.color.hobo_divider'))
          .strokeWidth(1)
          .margin({ left: this.dividerIndent })
      }
    }
    .width('100%')
  }
}

@Component
export struct HoboTopBar {
  barTitle: string = '';
  showBack: boolean = true;
  backAction: () => void = () => {
  };
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  @BuilderParam trailingBuilder: () => void = this.emptyTrailing;

  @Builder
  emptyTrailing() {
    Row() {
    }
    .width(0)
    .height(0)
  }

  build() {
    Row({ space: 12 }) {
      if (this.showBack) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(22)
          .fontColor([$r('app.color.hobo_text')])
          .width(32)
          .height(32)
          .onClick(() => this.backAction())
      }
      Text(this.barTitle)
        .fontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      this.trailingBuilder()
    }
    .width('100%')
    .height(HoboBar.HEIGHT + this.safeTop)
    .padding({ left: HoboSpace.PAGE, right: HoboSpace.PAGE, top: this.safeTop })
    .alignItems(VerticalAlign.Center)
    .backgroundColor($r('app.color.hobo_top_bar'))
  }
}
