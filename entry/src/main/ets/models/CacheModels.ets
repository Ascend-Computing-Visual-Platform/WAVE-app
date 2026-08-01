import {
  JobMetricsSummary,
  ProjectSummary,
  TrainingJobSummary,
  WorkspaceSummary
} from './ConsoleModels';
import { WaveUser } from './AuthModels';

export interface CachedSummary {
  updated_at: string;
  api_address: string;
  user: WaveUser;
  workspaces: Array<WorkspaceSummary>;
  projects: Array<ProjectSummary>;
  jobs: Array<TrainingJobSummary>;
}

export class CacheSanitizer {
  static jobs(jobs: Array<TrainingJobSummary>): Array<TrainingJobSummary> {
    return jobs.map((job: TrainingJobSummary) => {
      const source: JobMetricsSummary | null | undefined = job.metrics_summary;
      const metrics: JobMetricsSummary | null = source ? {
        loss: source.loss,
        epoch: source.epoch,
        total_epochs: source.total_epochs,
        progress: source.progress,
        map50: source.map50,
        map50_95: source.map50_95,
        precision: source.precision,
        recall: source.recall,
        fps: source.fps,
        speed_fps: source.speed_fps,
        error: source.error,
        failure_reason: source.failure_reason,
        agent_state: source.agent_state
      } : null;
      const cachedJob: TrainingJobSummary = {
        id: job.id,
        name: job.name,
        status: job.status,
        mode: job.mode,
        remote_job_id: job.remote_job_id,
        accelerator: job.accelerator,
        wave_project_id: job.wave_project_id,
        wave_version_id: job.wave_version_id,
        metrics_summary: metrics,
        created_at: job.created_at,
        updated_at: job.updated_at
      };
      return cachedJob;
    });
  }
}
