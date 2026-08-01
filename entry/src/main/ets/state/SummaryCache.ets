import { Context } from '@kit.AbilityKit';
import { JSON } from '@kit.ArkTS';
import { preferences } from '@kit.ArkData';
import { CachedSummary, CacheSanitizer } from '../models/CacheModels';
import { WaveUser } from '../models/AuthModels';
import {
  ProjectSummary,
  TrainingJobSummary,
  WorkspaceSummary
} from '../models/ConsoleModels';

const STORE_NAME: string = 'wave.mobile.summary-cache';
const SUMMARY_KEY: string = 'latest-summary';

export class SummaryCache {
  async save(context: Context, apiAddress: string, user: WaveUser,
    workspaces: Array<WorkspaceSummary>, projects: Array<ProjectSummary>,
    jobs: Array<TrainingJobSummary>): Promise<void> {
    const summary: CachedSummary = {
      updated_at: new Date().toISOString(),
      api_address: apiAddress,
      user: user,
      workspaces: workspaces,
      projects: projects,
      jobs: CacheSanitizer.jobs(jobs)
    };
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      await store.put(SUMMARY_KEY, JSON.stringify(summary));
      await store.flush();
    } catch (error) {
      // Cache failures must not block authenticated online data.
    }
  }

  async load(context: Context): Promise<CachedSummary | null> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      const value: preferences.ValueType = await store.get(SUMMARY_KEY, '');
      if (typeof value !== 'string' || value.length === 0) {
        return null;
      }
      return JSON.parse(value) as CachedSummary;
    } catch (error) {
      return null;
    }
  }

  async clear(context: Context): Promise<void> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      await store.delete(SUMMARY_KEY);
      await store.flush();
    } catch (error) {
    }
  }
}
