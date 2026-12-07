/* global axios */
import ApiClient from './ApiClient';

class PipelineAutomationsAPI extends ApiClient {
  constructor() {
    super('pipelines', { accountScoped: true });
  }

  get(pipelineId) {
    return axios.get(`${this.url}/${pipelineId}/pipeline_automations`);
  }

  create(pipelineId, data) {
    return axios.post(`${this.url}/${pipelineId}/pipeline_automations`, {
      pipeline_automation: data,
    });
  }

  update(pipelineId, id, data) {
    return axios.patch(
      `${this.url}/${pipelineId}/pipeline_automations/${id}`,
      { pipeline_automation: data }
    );
  }

  delete(pipelineId, id) {
    return axios.delete(
      `${this.url}/${pipelineId}/pipeline_automations/${id}`
    );
  }
}

export default new PipelineAutomationsAPI();
