import { bundleManager, common, ConfigurationConstant } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { HoboFileStore } from '../../data/HoboFileStore';
import { HoboNotifier } from '../../data/HoboNotifier';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboSettings } from '../../data/HoboSettings';
import { HoboStore } from '../../data/HoboStore';
import { HoboConstants } from '../../utils/HoboConstants';
import { HoboPalette } from '../../utils/HoboPalette';
import { HoboTheme } from '../../utils/HoboTheme';
import {
  HoboEmptyRouteParam,
  HoboLoginRouteParam,
  HoboProfileRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import {
  HoboFont,
  HoboGroupCard,
  HoboRadius,
  HoboSectionHeader,
  HoboSettingRow,
  HoboSpace,
  HoboTopBar
} from '../components/HoboCommon';

@Component
export struct HoboSettingsPage {
  @State themeMode: string = HoboConstants.THEME_SYSTEM;
  @State followOn: boolean = true;
  @State recommendOn: boolean = true;
  @State circleOn: boolean = true;
  @State specialOn: boolean = true;
  @State favoritesOn: boolean = true;
  @State nearbyOn: boolean = true;
  @State favoriteSync: boolean = true;
  @State autoHide: boolean = true;
  @State notifyOn: boolean = true;
  @State notifyInterval: number = 5;
  @State bodyScale: number = 100;
  @State backgroundUri: string = '';
  @State backgroundBlur: number = 0;
  @State glassLevel: number = 1;
  @StorageLink('hoboBottomGlass') bottomGlass: boolean = false;
  @StorageLink('hoboWaterfallMode') waterfallMode: boolean = false;
  @State hue: number = 32;
  @State saturation: number = 100;
  @State brightValue: number = 100;
  @State version: string = '';
  @State dialogVisible: boolean = false;
  @State dialogKind: string = 'choice';
  @State dialogTitle: string = '';
  @State dialogOptions: string[] = [];
  @State dialogSelected: number = -1;
  @State widthVp: number = 360;
  @StorageProp('hoboUid') uid: string = '';
  @StorageProp('hoboName') userName: string = '';
  @StorageProp('hoboAvatar') avatar: string = '';
  @StorageLink('hoboGuest') guest: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private pathStack: NavPathStack = new NavPathStack();
  private dialogAction: (index: number) => void = () => {
    return;
  };

  aboutToAppear(): void {
    const settings: HoboSettings = HoboSettings.load();
    this.themeMode = settings.themeMode;
    this.followOn = settings.visibleTabs.indexOf('follow') >= 0;
    this.recommendOn = settings.visibleTabs.indexOf('recommend') >= 0;
    this.circleOn = settings.visibleTabs.indexOf('circle') >= 0;
    this.specialOn = settings.visibleTabs.indexOf('special') >= 0;
    this.favoritesOn = settings.visibleTabs.indexOf('favorites') >= 0;
    this.nearbyOn = settings.visibleTabs.indexOf('nearby') >= 0;
    this.favoriteSync = settings.favoriteSync;
    this.autoHide = settings.autoHideBars;
    this.notifyOn = settings.notificationEnabled;
    this.notifyInterval = settings.notificationInterval;
    this.bodyScale = settings.bodyScale;
    this.backgroundUri = settings.backgroundUri;
    this.backgroundBlur = settings.backgroundBlur;
    this.glassLevel = settings.glassLevel;
    this.bottomGlass = settings.bottomGlass;
    this.waterfallMode = settings.waterfallMode;
    AppStorage.setOrCreate('hoboBottomGlass', settings.bottomGlass);
    AppStorage.setOrCreate('hoboWaterfallMode', settings.waterfallMode);
    this.hue = settings.hue;
    this.saturation = settings.saturation;
    this.brightValue = settings.brightness;
    AppStorage.setOrCreate('hoboFontScale', this.bodyScale);
    try {
      this.widthVp = this.getUIContext().px2vp(display.getDefaultDisplaySync().width);
    } catch (error) {
      this.widthVp = 360;
    }
    try {
      const info: bundleManager.BundleInfo =
        bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.version = info.versionName;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.version = err.message ?? '';
    }
  }

  private toast(message: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private themeLabel(): string {
    if (this.themeMode === HoboConstants.THEME_LIGHT) {
      return '浅色';
    }
    if (this.themeMode === HoboConstants.THEME_DARK) {
      return '深色';
    }
    return '跟随系统';
  }

  private applyTheme(mode: string): void {
    const hostContext = this.getUIContext().getHostContext();
    let systemDark: boolean = false;
    if (hostContext !== undefined) {
      const abilityContext: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      systemDark = abilityContext.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    HoboTheme.apply(mode, systemDark);
    HoboStore.setThemeMode(mode);
    this.themeMode = mode;
    const settings: HoboSettings = HoboSettings.load();
    settings.themeMode = mode;
    settings.save();
  }

  private fontScaleLabel(): string {
    const percent: string = this.bodyScale.toString() + '%';
    return '正文 ' + percent + ' · 转发 ' + percent + ' · 评论 ' + percent + ' · 楼中楼 ' + percent;
  }

  private blurLabel(): string {
    if (this.backgroundBlur === 10) {
      return '轻';
    }
    if (this.backgroundBlur === 20) {
      return '中';
    }
    if (this.backgroundBlur === 30) {
      return '强';
    }
    return '无';
  }

  private glassLabel(): string {
    if (this.glassLevel === 0) {
      return '清透';
    }
    if (this.glassLevel === 2) {
      return '关闭';
    }
    return '磨砂';
  }

  private backgroundLabel(): string {
    return this.backgroundUri.length > 0 ? '已设置 · 仅本机' : '未设置 · 支持模糊度调整';
  }

  private saveTabs(): void {
    const tabs: string[] = [];
    if (this.followOn) {
      tabs.push('follow');
    }
    if (this.recommendOn) {
      tabs.push('recommend');
    }
    if (this.circleOn) {
      tabs.push('circle');
    }
    if (this.specialOn) {
      tabs.push('special');
    }
    if (this.favoritesOn) {
      tabs.push('favorites');
    }
    if (this.nearbyOn) {
      tabs.push('nearby');
    }
    if (tabs.length === 0) {
      tabs.push('recommend');
      this.recommendOn = true;
    }
    const settings: HoboSettings = HoboSettings.load();
    settings.visibleTabs = tabs;
    settings.save();
    const version: number = AppStorage.get<number>('hoboVisibleTabsVersion') ?? 0;
    AppStorage.setOrCreate('hoboVisibleTabsVersion', version + 1);
  }

  private saveSwitch(): void {
    const settings: HoboSettings = HoboSettings.load();
    settings.favoriteSync = this.favoriteSync;
    settings.autoHideBars = this.autoHide;
    settings.notificationEnabled = this.notifyOn;
    settings.notificationInterval = this.notifyInterval;
    settings.save();
    AppStorage.setOrCreate('hoboAutoHideBars', this.autoHide);
    AppStorage.setOrCreate('hoboChromeVisible', true);
  }

  private applyNotifyInterval(value: number): void {
    this.notifyInterval = value;
    const settings: HoboSettings = HoboSettings.load();
    settings.notificationInterval = value;
    settings.save();
    if (this.notifyOn) {
      HoboNotifier.start(value);
    }
  }

  private async logout(): Promise<void> {
    await HoboRepo.logout();
    this.pathStack.clear();
    this.toast($r('app.string.hobo_logout'));
  }

  private applyFontScale(value: number): void {
    this.bodyScale = value;
    AppStorage.setOrCreate('hoboFontScale', value);
    const settings: HoboSettings = HoboSettings.load();
    settings.bodyScale = value;
    settings.save();
  }

  private async pickBackground(): Promise<void> {
    try {
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length === 0) {
        return;
      }
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        return;
      }
      const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      const dest: string = context.filesDir + '/hobo/background_' + Date.now().toString() + '.jpg';
      fs.copyFileSync(result.photoUris[0], dest);
      this.backgroundUri = dest;
      AppStorage.setOrCreate('hoboBackgroundUri', dest);
      const settings: HoboSettings = HoboSettings.load();
      settings.backgroundUri = dest;
      await settings.save();
      this.toast('背景图已更新');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.toast(err.message ?? '选择背景图失败');
    }
  }

  private clearBackground(): void {
    this.backgroundUri = '';
    AppStorage.setOrCreate('hoboBackgroundUri', '');
    const settings: HoboSettings = HoboSettings.load();
    settings.backgroundUri = '';
    settings.save();
    this.toast('背景图已清除');
  }

  private applyBackgroundBlur(value: number): void {
    this.backgroundBlur = value;
    AppStorage.setOrCreate('hoboBackgroundBlur', value);
    const settings: HoboSettings = HoboSettings.load();
    settings.backgroundBlur = value;
    settings.save();
  }

  private applyGlassLevel(value: number): void {
    this.glassLevel = value;
    AppStorage.setOrCreate('hoboGlassLevel', value);
    const settings: HoboSettings = HoboSettings.load();
    settings.glassLevel = value;
    settings.save();
  }

  private applyBottomGlass(value: boolean): void {
    this.bottomGlass = value;
    AppStorage.setOrCreate('hoboBottomGlass', value);
    const settings: HoboSettings = HoboSettings.load();
    settings.bottomGlass = value;
    settings.save();
  }

  private applyWaterfallMode(value: boolean): void {
    this.waterfallMode = value;
    AppStorage.setOrCreate('hoboWaterfallMode', value);
    const settings: HoboSettings = HoboSettings.load();
    settings.waterfallMode = value;
    settings.save();
  }

  private previewColor(): string {
    return HoboPalette.fromHsv(this.hue, this.saturation, this.brightValue);
  }

  private updateHsv(hue: number, saturation: number, brightness: number, save: boolean): void {
    this.hue = hue;
    this.saturation = saturation;
    this.brightValue = brightness;
    const color: string = HoboPalette.fromHsv(hue, saturation, brightness);
    AppStorage.setOrCreate('hoboAccentColor', color);
    if (save) {
      const settings: HoboSettings = HoboSettings.load();
      settings.hue = hue;
      settings.saturation = saturation;
      settings.brightness = brightness;
      settings.save();
    }
  }

  private async clearCache(): Promise<void> {
    HoboFileStore.clearAll();
    await HoboStore.clearSearchHistory();
    this.toast('缓存已清除');
  }

  private async clearHistory(): Promise<void> {
    await HoboStore.clearSearchHistory();
    this.toast('浏览历史已清除');
  }

  private openRoute(name: string, param: Object): void {
    this.pathStack.pushDestinationByName(name, param)
      .catch((error: BusinessError) => {
        this.toast(error.message);
      });
  }

  private openChoice(title: string, options: string[], selected: number,
    action: (index: number) => void): void {
    this.dialogKind = 'choice';
    this.dialogTitle = title;
    this.dialogOptions = options;
    this.dialogSelected = selected;
    this.dialogAction = action;
    this.dialogVisible = true;
  }

  private openPanel(title: string, kind: string): void {
    this.dialogKind = kind;
    this.dialogTitle = title;
    this.dialogOptions = [];
    this.dialogSelected = -1;
    this.dialogAction = () => {
      return;
    };
    this.dialogVisible = true;
  }

  private closeDialog(): void {
    this.dialogVisible = false;
  }

  private showFontSheet(): void {
    const values: number[] = [85, 100, 115, 130];
    this.openChoice('字体与字号', ['小（85%）', '标准（100%）', '大（115%）', '特大（130%）'],
      values.indexOf(this.bodyScale), (index: number) => {
        this.applyFontScale(values[index]);
      });
  }

  private showThemeSheet(): void {
    const modes: string[] = [
      HoboConstants.THEME_SYSTEM,
      HoboConstants.THEME_LIGHT,
      HoboConstants.THEME_DARK
    ];
    this.openChoice('深色模式', ['跟随系统', '浅色', '深色'], modes.indexOf(this.themeMode),
      (index: number) => {
        this.applyTheme(modes[index]);
      });
  }

  private showBackgroundSheet(): void {
    this.openChoice('自定义背景', ['从相册选择', '清除背景图'], -1, (index: number) => {
      if (index === 0) {
        this.pickBackground();
      } else {
        this.clearBackground();
      }
    });
  }

  private showBlurSheet(): void {
    const values: number[] = [0, 10, 20, 30];
    this.openChoice('背景模糊', ['无', '轻', '中', '强'], values.indexOf(this.backgroundBlur),
      (index: number) => {
        this.applyBackgroundBlur(values[index]);
      });
  }

  private showGlassSheet(): void {
    const values: number[] = [0, 1, 2];
    this.openChoice('液态玻璃样式', ['清透', '磨砂', '关闭'], values.indexOf(this.glassLevel),
      (index: number) => {
        this.applyGlassLevel(values[index]);
      });
  }

  private showIntervalSheet(): void {
    const values: number[] = [1, 5, 15, 30];
    this.openChoice('自动检查间隔', ['1 分钟', '5 分钟', '15 分钟', '30 分钟'],
      values.indexOf(this.notifyInterval), (index: number) => {
        this.applyNotifyInterval(values[index]);
      });
  }

  @Builder
  accountCard() {
    Row({ space: 12 }) {
      if (this.avatar.length > 0) {
        Image(this.avatar)
          .width(44)
          .height(44)
          .borderRadius(22)
          .objectFit(ImageFit.Cover)
          .backgroundColor($r('app.color.hobo_bg'))
      } else {
        Text('H')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .width(44)
          .height(44)
          .textAlign(TextAlign.Center)
          .borderRadius(22)
          .backgroundColor(this.accent)
      }
      Column({ space: 3 }) {
        Text(this.guest ? '访客模式' : (this.userName.length > 0 ? this.userName : '微博账号'))
          .fontSize(HoboFont.NAME)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(this.guest ? '未登录' : '网页登录态')
          .fontSize(HoboFont.SUBTITLE)
          .fontColor($r('app.color.hobo_text_secondary'))
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text('主页')
        .fontSize(HoboFont.SUBTITLE)
        .fontColor(this.accent)
        .onClick(() => {
          if (this.uid.length > 0) {
            this.openRoute('HoboProfile', new HoboProfileRouteParam(this.uid));
          } else {
            this.openRoute('HoboLogin', new HoboLoginRouteParam(true));
          }
        })
    }
    .width('100%')
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
  }

  @Builder
  palettePanel() {
    Column({ space: 10 }) {
        Row({ space: 8 }) {
          Text('')
            .width(28)
            .height(28)
            .borderRadius(14)
            .backgroundColor(this.previewColor())
          Text('拖动滑块调整强调色')
            .fontSize(HoboFont.SUBTITLE)
            .fontColor($r('app.color.hobo_text_secondary'))
          Blank()
          Text(this.previewColor())
            .fontSize(HoboFont.META)
            .fontColor($r('app.color.hobo_text_tertiary'))
        }
        .width('100%')

        Row({ space: 8 }) {
          Text('色相')
            .fontSize(HoboFont.META)
            .fontColor($r('app.color.hobo_text'))
            .width(32)
          Slider({ value: this.hue, min: 0, max: 360, step: 1 })
            .layoutWeight(1)
            .selectedColor(this.previewColor())
            .onChange((value: number, mode: SliderChangeMode) => {
              this.updateHsv(value, this.saturation, this.brightValue, mode === SliderChangeMode.End);
            })
        }
        .width('100%')

        Row({ space: 8 }) {
          Text('饱和')
            .fontSize(HoboFont.META)
            .fontColor($r('app.color.hobo_text'))
            .width(32)
          Slider({ value: this.saturation, min: 20, max: 100, step: 1 })
            .layoutWeight(1)
            .selectedColor(this.previewColor())
            .onChange((value: number, mode: SliderChangeMode) => {
              this.updateHsv(this.hue, value, this.brightValue, mode === SliderChangeMode.End);
            })
        }
        .width('100%')

        Row({ space: 8 }) {
          Text('明度')
            .fontSize(HoboFont.META)
            .fontColor($r('app.color.hobo_text'))
            .width(32)
          Slider({ value: this.brightValue, min: 40, max: 100, step: 1 })
            .layoutWeight(1)
            .selectedColor(this.previewColor())
            .onChange((value: number, mode: SliderChangeMode) => {
              this.updateHsv(this.hue, this.saturation, value, mode === SliderChangeMode.End);
            })
        }
        .width('100%')
    }
    .width('100%')
  }

  @Builder
  tabsPanel() {
    HoboGroupCard() {
        HoboSettingRow({
          rowIcon: $r('sys.symbol.house'),
          rowTitle: '关注',
          showChevron: false,
          showSwitch: true,
          switchOn: this.followOn,
          onSwitchChange: (isOn: boolean) => {
            this.followOn = isOn;
            this.saveTabs();
          }
        })
        HoboSettingRow({
          rowIcon: $r('sys.symbol.star'),
          rowTitle: '推荐',
          showChevron: false,
          showSwitch: true,
          switchOn: this.recommendOn,
          onSwitchChange: (isOn: boolean) => {
            this.recommendOn = isOn;
            this.saveTabs();
          }
        })
        HoboSettingRow({
          rowIcon: $r('sys.symbol.person_2'),
          rowTitle: '好友圈',
          showChevron: false,
          showSwitch: true,
          switchOn: this.circleOn,
          onSwitchChange: (isOn: boolean) => {
            this.circleOn = isOn;
            this.saveTabs();
          }
        })
        HoboSettingRow({
          rowIcon: $r('sys.symbol.heart'),
          rowTitle: '特别关注',
          showChevron: false,
          showSwitch: true,
          switchOn: this.specialOn,
          onSwitchChange: (isOn: boolean) => {
            this.specialOn = isOn;
            this.saveTabs();
          }
        })
        HoboSettingRow({
          rowIcon: $r('sys.symbol.bookmark'),
          rowTitle: '收藏',
          showChevron: false,
          showSwitch: true,
          switchOn: this.favoritesOn,
          onSwitchChange: (isOn: boolean) => {
            this.favoritesOn = isOn;
            this.saveTabs();
          }
        })
        HoboSettingRow({
          rowIcon: $r('sys.symbol.compass'),
          rowTitle: '同城',
          showChevron: false,
          showSwitch: true,
          showDivider: false,
          switchOn: this.nearbyOn,
          onSwitchChange: (isOn: boolean) => {
            this.nearbyOn = isOn;
            this.saveTabs();
          }
        })
    }
  }

  @Builder
  choiceDialog() {
    Column() {
      Text(this.dialogTitle)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.hobo_text'))
        .width('100%')
        .textAlign(TextAlign.Start)
        .margin({ bottom: 8 })

      if (this.dialogKind === 'choice') {
        Column({ space: 0 }) {
          ForEach(this.dialogOptions, (label: string, index: number) => {
            Row({ space: 10 }) {
              Text(label)
                .fontSize(18)
                .fontColor($r('app.color.hobo_text'))
                .layoutWeight(1)
                .textAlign(TextAlign.Start)
              if (this.dialogSelected === index) {
                SymbolGlyph($r('sys.symbol.checkmark'))
                  .fontSize(18)
                  .fontColor([this.accent])
              }
            }
            .width('100%')
            .height(52)
            .onClick(() => {
              const callback: (index: number) => void = this.dialogAction;
              this.closeDialog();
              callback(index);
            })
          }, (label: string, index: number): string => label + index.toString())
        }
        .width('100%')
      } else if (this.dialogKind === 'palette') {
        Column() {
          this.palettePanel()
        }
        .width('100%')
        .padding({ top: 8 })
      } else {
        Column() {
          this.tabsPanel()
        }
        .width('100%')
        .padding({ top: 8 })
      }

      Button('取消')
        .width('100%')
        .height(54)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .borderRadius(27)
        .backgroundColor(this.accent)
        .margin({ top: 16 })
        .onClick(() => this.closeDialog())
    }
    .width('86%')
    .padding({ left: 24, right: 24, top: 24, bottom: 24 })
    .borderRadius(32)
    .backgroundColor($r('app.color.hobo_surface'))
    .shadow({ radius: 30, color: '#33000000', offsetX: 0, offsetY: 8 })
    .onClick(() => {
      return;
    })
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          HoboTopBar({
            barTitle: '设置',
            backAction: () => {
              this.pathStack.pop();
            }
          })

        Scroll() {
          Column({ space: 0 }) {
            Column() {
              this.accountCard()
            }
            .padding({ left: HoboSpace.GROUP_TITLE, right: HoboSpace.GROUP_TITLE, top: 12 })

            HoboSectionHeader({ sectionText: '外观' })
            HoboGroupCard() {
              HoboSettingRow({
                rowIcon: $r('sys.symbol.moon'),
                rowTitle: '深色模式',
                rowSubtitle: this.themeLabel(),
                onRowTap: () => {
                  this.showThemeSheet();
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.textformat'),
                rowTitle: '字体与字号',
                rowSubtitle: this.fontScaleLabel(),
                onRowTap: () => {
                  this.showFontSheet();
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.paintpalette'),
                rowTitle: '强调色',
                rowSubtitle: '当前 ' + this.previewColor() + ' · 点击调色',
                onRowTap: () => {
                  this.openPanel('强调色', 'palette');
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.rectangle_on_rectangle'),
                rowTitle: '液态玻璃',
                rowSubtitle: '折射高光、磨砂透镜与按压回弹',
                showChevron: false,
                showSwitch: true,
                showDivider: false,
                switchOn: this.bottomGlass,
                onSwitchChange: (isOn: boolean) => {
                  this.applyBottomGlass(isOn);
                }
              })
            }

            HoboSectionHeader({ sectionText: '浏览' })
            HoboGroupCard() {
              HoboSettingRow({
                rowIcon: $r('sys.symbol.line_3_horizontal'),
                rowTitle: '微博页栏目',
                rowSubtitle: '自定义首页一级栏目',
                onRowTap: () => {
                  this.openPanel('微博页栏目', 'tabs');
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.rectangle_on_rectangle'),
                rowTitle: '瀑布流浏览',
                rowSubtitle: '首页以双列不定高卡片浏览',
                showChevron: false,
                showSwitch: true,
                switchOn: this.waterfallMode,
                onSwitchChange: (isOn: boolean) => {
                  this.applyWaterfallMode(isOn);
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.house'),
                rowTitle: '附近城市',
                rowSubtitle: '选择同城栏目城市',
                showDivider: false,
                onRowTap: () => {
                  this.openRoute('HoboNearbyCities', new HoboEmptyRouteParam());
                }
              })
            }

            HoboSectionHeader({ sectionText: '互动' })
            HoboGroupCard() {
              HoboSettingRow({
                rowIcon: $r('sys.symbol.bookmark'),
                rowTitle: '收藏同步到微博',
                rowSubtitle: '收藏时同时写进微博收藏夹，网页版也看得到',
                showChevron: false,
                showSwitch: true,
                switchOn: this.favoriteSync,
                onSwitchChange: (isOn: boolean) => {
                  this.favoriteSync = isOn;
                  this.saveSwitch();
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.arrow_clockwise'),
                rowTitle: '下滑自动隐藏顶栏与底栏',
                rowSubtitle: '向下浏览时收起，回滑时重新出现',
                showChevron: false,
                showSwitch: true,
                showDivider: false,
                switchOn: this.autoHide,
                onSwitchChange: (isOn: boolean) => {
                  this.autoHide = isOn;
                  this.saveSwitch();
                }
              })
            }

            HoboSectionHeader({ sectionText: '通知' })
            HoboGroupCard() {
              HoboSettingRow({
                rowIcon: $r('sys.symbol.bell'),
                rowTitle: '通知中心',
                rowSubtitle: '查看评论、点赞与@我的提醒',
                onRowTap: () => {
                  this.openRoute('HoboNotifications', new HoboEmptyRouteParam());
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.bell'),
                rowTitle: '通知提醒',
                rowSubtitle: '有新评论、点赞时提醒',
                showChevron: false,
                showSwitch: true,
                switchOn: this.notifyOn,
                onSwitchChange: (isOn: boolean) => {
                  this.notifyOn = isOn;
                  this.saveSwitch();
                  if (isOn) {
                    HoboNotifier.start(this.notifyInterval);
                  } else {
                    HoboNotifier.stop();
                  }
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.clock'),
                rowTitle: '自动检查',
                rowSubtitle: '每 ' + this.notifyInterval.toString() + ' 分钟',
                showDivider: false,
                onRowTap: () => {
                  this.showIntervalSheet();
                }
              })
            }

            HoboSectionHeader({ sectionText: '数据' })
            HoboGroupCard() {
              HoboSettingRow({
                rowIcon: $r('sys.symbol.star'),
                rowTitle: '收藏',
                rowSubtitle: '本地与微博收藏',
                onRowTap: () => {
                  this.openRoute('HoboFavorites', new HoboEmptyRouteParam());
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.bookmark'),
                rowTitle: '超话',
                rowSubtitle: '我关注的超话',
                onRowTap: () => {
                  this.openRoute('HoboSuperTopicHub', new HoboEmptyRouteParam());
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.trash'),
                rowTitle: '清除接口缓存',
                rowSubtitle: '只清网络缓存，不动登录态',
                showChevron: false,
                onRowTap: () => {
                  this.clearCache();
                }
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.trash'),
                rowTitle: '清除浏览历史',
                isDanger: true,
                showChevron: false,
                showDivider: false,
                onRowTap: () => {
                  this.clearHistory();
                }
              })
            }

            Column() {
              HoboGroupCard() {
                HoboSettingRow({
                  rowIcon: $r('sys.symbol.rectangle_on_rectangle'),
                  rowTitle: '退出登录',
                  isDanger: true,
                  showChevron: false,
                  showDivider: false,
                  onRowTap: () => {
                    this.logout();
                  }
                })
              }
            }
            .padding({ left: HoboSpace.GROUP_TITLE, right: HoboSpace.GROUP_TITLE, top: 14 })

            HoboSectionHeader({ sectionText: '关于' })
            HoboGroupCard() {
              HoboSettingRow({
                rowIcon: $r('sys.symbol.info_circle'),
                rowTitle: 'Hobo',
                rowSubtitle: '开源微博客户端',
                showChevron: false
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.info_circle'),
                rowTitle: '版本',
                rowSubtitle: this.version.length > 0 ? this.version : '1.0.0',
                showChevron: false
              })
              HoboSettingRow({
                rowIcon: $r('sys.symbol.arrow_up_right'),
                rowTitle: 'GitHub 发布页',
                rowSubtitle: '查看最新版本说明与安装包',
                showDivider: false,
                onRowTap: () => {
                  this.openRoute('HoboWebPage',
                    new HoboWebRouteParam('https://github.com/ashshay/hobo/releases', 'GitHub'));
                }
              })
            }

            Column() {
              Text('')
                .height(24)
            }
            .width('100%')
          }
          .width('100%')
          .padding({ bottom: 24 })
        }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
        }
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.hobo_bg'))

        if (this.dialogVisible) {
          Stack({ alignContent: Alignment.Center }) {
            this.choiceDialog()
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#66000000')
          .onClick(() => this.closeDialog())
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}

@Builder
export function HoboSettingsBuilder(): void {
  HoboSettingsPage()
}
