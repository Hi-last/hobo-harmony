import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { notificationManager } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboMessage } from './HoboModels';
import { HoboRepo } from './HoboRepo';
import { HoboStore } from './HoboStore';
import { HoboSettings } from './HoboSettings';

const DOMAIN: number = 0x011c;

export class HoboNotifier {
  private static initialized: boolean = false;
  private static active: boolean = false;
  private static timer: number = -1;
  private static checking: boolean = false;

  static async init(context: common.UIAbilityContext): Promise<void> {
    HoboNotifier.initialized = true;
    try {
      await notificationManager.requestEnableNotification(context);
    } catch (error) {
      hilog.warn(DOMAIN, 'HoboNotifier', 'notification permission not enabled');
    }
  }

  static start(intervalMinutes: number): void {
    HoboNotifier.stop();
    HoboNotifier.active = true;
    const minutes: number = intervalMinutes > 0 ? intervalMinutes : 5;
    HoboNotifier.check();
    HoboNotifier.timer = setInterval(() => {
      HoboNotifier.check();
    }, minutes * 60 * 1000);
  }

  static stop(): void {
    HoboNotifier.active = false;
    if (HoboNotifier.timer >= 0) {
      clearInterval(HoboNotifier.timer);
      HoboNotifier.timer = -1;
    }
  }

  static async check(): Promise<void> {
    if (HoboNotifier.checking || !HoboNotifier.initialized) {
      return;
    }
    const settings: HoboSettings = HoboSettings.load();
    if (!settings.notificationEnabled) {
      return;
    }
    HoboNotifier.checking = true;
    try {
      const comments: HoboMessage[] = await HoboRepo.messages('/message/cmt', 1);
      const likes: HoboMessage[] = await HoboRepo.messages('/message/attitude', 1);
      let latestId: string = '';
      if (comments.length > 0) {
        latestId = comments[0].id;
      }
      if (likes.length > 0 && HoboNotifier.numeric(likes[0].id) > HoboNotifier.numeric(latestId)) {
        latestId = likes[0].id;
      }
      if (latestId.length === 0) {
        return;
      }
      const last: string = await HoboStore.loadLastNoticeId();
      await HoboStore.saveLastNoticeId(latestId);
      if (HoboNotifier.active && last.length > 0 && last !== latestId) {
        HoboNotifier.publish('你有新的评论或赞');
      }
    } catch (error) {
      return;
    } finally {
      HoboNotifier.checking = false;
    }
  }

  private static publish(text: string): void {
    const request: notificationManager.NotificationRequest = {
      id: 1001,
      content: {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: 'Hobo',
          text: text,
          additionalText: ''
        }
      }
    };
    notificationManager.publish(request, (err: BusinessError) => {
      if (err) {
        hilog.warn(DOMAIN, 'HoboNotifier', 'publish failed: %{public}s', err.message);
      }
    });
  }

  private static numeric(id: string): number {
    const value: number = Number.parseInt(id, 10);
    return Number.isNaN(value) ? 0 : value;
  }
}
