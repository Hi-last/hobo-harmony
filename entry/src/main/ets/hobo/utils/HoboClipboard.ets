import { pasteboard } from '@kit.BasicServicesKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x011d;

export class HoboClipboard {
  static copy(text: string): void {
    if (text.length === 0) {
      return;
    }
    try {
      const data: pasteboard.PasteData = pasteboard.createData(
        pasteboard.MIMETYPE_TEXT_PLAIN, text);
      pasteboard.getSystemPasteboard().setData(data).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboClipboard', 'copy failed: %{public}s', error.message);
      });
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(DOMAIN, 'HoboClipboard', 'copy failed: %{public}s', err.message);
    }
  }
}
