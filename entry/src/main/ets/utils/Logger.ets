import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0xF0F0;
const TAG = 'PDBReader';

export class Logger {
  static info(msg: string): void {
    hilog.info(DOMAIN, TAG, '%{public}s', msg);
  }

  static error(msg: string): void {
    hilog.error(DOMAIN, TAG, '%{public}s', msg);
  }
}
