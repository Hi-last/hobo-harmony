import { HoboFeedPage, HoboStatus } from './HoboModels';
import { HoboArrayDataSource } from './HoboDataSource';
import { HoboRepo } from './HoboRepo';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x0106;

export class HoboFeedController {
  tab: string = '';
  cursor: string = '';
  hasMore: boolean = true;
  loading: boolean = false;
  started: boolean = false;
  error: string = '';
  dataSource: HoboArrayDataSource<HoboStatus> = new HoboArrayDataSource<HoboStatus>();
  private seenIds: Set<string> = new Set<string>();

  constructor(tab: string) {
    this.tab = tab;
  }

  async load(reset: boolean): Promise<void> {
    if (this.loading) {
      return;
    }
    this.loading = true;
    if (reset) {
      this.cursor = '';
      this.hasMore = true;
      this.error = '';
    }
    try {
      const page: HoboFeedPage = await HoboRepo.feed(this.tab, this.cursor);
      const unique: HoboStatus[] = this.dedupe(page.items, reset);
      if (reset) {
        this.dataSource.setData(unique);
      } else {
        this.dataSource.append(unique);
      }
      this.cursor = page.cursor === null ? '' : page.cursor;
      this.hasMore = page.hasMore && this.cursor.length > 0;
      this.started = true;
    } catch (error) {
      this.error = this.messageOf(error);
      hilog.error(DOMAIN, 'HoboFeedController', 'feed %{public}s failed: %{public}s', this.tab, this.error);
    } finally {
      this.loading = false;
    }
  }

  indexOf(id: string): number {
    const items: HoboStatus[] = this.dataSource.snapshot();
    for (let index = 0; index < items.length; index++) {
      if (items[index].id === id) {
        return index;
      }
    }
    return -1;
  }

  replace(status: HoboStatus): void {
    const index: number = this.indexOf(status.id);
    if (index >= 0) {
      this.dataSource.update(index, status);
    }
  }

  private messageOf(error: Error): string {
    return HoboRepo.messageOf(error);
  }

  private dedupe(items: HoboStatus[], reset: boolean): HoboStatus[] {
    if (reset) {
      this.seenIds.clear();
    }
    const result: HoboStatus[] = [];
    for (let index = 0; index < items.length; index++) {
      const item: HoboStatus = items[index];
      if (item.id.length === 0 || this.seenIds.has(item.id)) {
        continue;
      }
      this.seenIds.add(item.id);
      result.push(item);
    }
    return result;
  }
}
