import { http } from '@kit.NetworkKit';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { fileIo } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { HoboVideoRouteParam } from '../../model/HoboRouteParams';
import { HoboTopBar } from '../components/HoboCommon';

@Component
export struct HoboVideoPage {
  @State param: HoboVideoRouteParam = new HoboVideoRouteParam('');
  @State quality: string = 'hd';
  @State speed: number = 1;
  @State fullscreen: boolean = false;
  @State saving: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();
  private controller: VideoController = new VideoController();

  private currentUrl(): string {
    if (this.quality === 'sd') {
      if (this.param.sdUrl.length > 0) {
        return this.param.sdUrl;
      }
      if (this.param.url.length > 0) {
        return this.param.url;
      }
    }
    if (this.param.hdUrl.length > 0) {
      return this.param.hdUrl;
    }
    return this.param.url;
  }

  private async toggleFullscreen(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
    try {
      const windowClass = context.windowStage.getMainWindowSync();
      if (this.fullscreen) {
        this.controller.exitFullscreen();
        await windowClass.setPreferredOrientation(window.Orientation.PORTRAIT);
        this.fullscreen = false;
      } else {
        this.controller.requestFullscreen(true);
        await windowClass.setPreferredOrientation(window.Orientation.LANDSCAPE);
        this.fullscreen = true;
      }
    } catch (error) {
      this.toast('全屏切换失败');
    }
  }

  private async saveVideo(): Promise<void> {
    if (this.saving) {
      return;
    }
    const url: string = this.currentUrl();
    if (url.length === 0) {
      return;
    }
    this.saving = true;
    const request: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await request.request(url, {
        method: http.RequestMethod.GET,
        header: { 'Referer': 'https://m.weibo.cn/' },
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 60000,
        readTimeout: 180000
      });
      if (response.responseCode !== 200) {
        this.toast('视频下载失败');
        return;
      }
      const data: ArrayBuffer = response.result as ArrayBuffer;
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        return;
      }
      const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(context);
      const uri: string = await helper.createAsset(photoAccessHelper.PhotoType.VIDEO, 'mp4');
      const file: fileIo.File = await fileIo.open(uri, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE);
      try {
        await fileIo.write(file.fd, data);
      } finally {
        await fileIo.close(file.fd);
      }
      this.toast('视频已保存到相册');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.toast(err.message ?? '保存失败');
    } finally {
      request.destroy();
      this.saving = false;
    }
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  @Builder
  chip(label: string, active: boolean, onTap: () => void) {
    Text(label)
      .fontSize(12)
      .fontColor(active ? Color.White : $r('app.color.hobo_text_secondary'))
      .height(30)
      .padding({ left: 12, right: 12 })
      .borderRadius(15)
      .backgroundColor(active ? $r('app.color.hobo_accent') : $r('app.color.hobo_surface'))
      .onClick(onTap)
  }

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: '视频',
          backAction: () => {
            this.pathStack.pop();
          }
        })
        if (this.currentUrl().length === 0) {
          Text('视频地址为空')
            .fontSize(14)
            .fontColor($r('app.color.hobo_text_secondary'))
            .width('100%')
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
        } else {
          Video({
            src: this.currentUrl(),
            currentProgressRate: this.speed,
            previewUri: this.param.cover,
            controller: this.controller
          })
            .width('100%')
            .layoutWeight(1)
            .autoPlay(true)
            .controls(true)
            .objectFit(ImageFit.Contain)
            .backgroundColor(Color.Black)
        }

        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Text('清晰度')
              .fontSize(12)
              .fontColor($r('app.color.hobo_text_secondary'))
            this.chip('高清', this.quality === 'hd', () => {
              this.quality = 'hd';
            })
            this.chip('流畅', this.quality === 'sd', () => {
              this.quality = 'sd';
            })
            Blank()
          }
          .width('100%')
          Row({ space: 8 }) {
            Text('倍速')
              .fontSize(12)
              .fontColor($r('app.color.hobo_text_secondary'))
            this.chip('0.5x', this.speed === 0.5, () => {
              this.speed = 0.5;
            })
            this.chip('1.0x', this.speed === 1, () => {
              this.speed = 1;
            })
            this.chip('1.5x', this.speed === 1.5, () => {
              this.speed = 1.5;
            })
            this.chip('2.0x', this.speed === 2, () => {
              this.speed = 2;
            })
            Blank()
          }
          .width('100%')
          Row({ space: 10 }) {
            Button(this.fullscreen ? '退出全屏' : '横屏全屏')
              .height(34)
              .fontSize(12)
              .borderRadius(17)
              .backgroundColor($r('app.color.hobo_surface'))
              .fontColor($r('app.color.hobo_text'))
              .onClick(() => {
                this.toggleFullscreen();
              })
            SaveButton()
              .height(34)
              .onClick(async (event: ClickEvent, result: SaveButtonOnClickResult) => {
                if (result === SaveButtonOnClickResult.SUCCESS) {
                  await this.saveVideo();
                } else {
                  this.toast('保存授权失败');
                }
              })
            Blank()
          }
          .width('100%')
          if (this.param.title.length > 0) {
            Text(this.param.title)
              .fontSize(12)
              .fontColor($r('app.color.hobo_text_secondary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
        }
        .width('100%')
        .padding(14)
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
        this.param = context.pathInfo.param as HoboVideoRouteParam;
        this.quality = this.param.hdUrl.length > 0 ? 'hd' : 'sd';
      }
    })
  }
}

@Builder
export function HoboVideoBuilder(): void {
  HoboVideoPage()
}
