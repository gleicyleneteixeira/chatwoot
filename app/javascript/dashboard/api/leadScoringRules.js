/* global axios */
import ApiClient from './ApiClient';

class LeadScoringRulesAPI extends ApiClient {
  constructor() {
    super('pipelines', { accountScoped: true });
  }

  get(pipelineId) {
    return axios.get(`${this.url}/${pipelineId}/lead_scoring_rules`);
  }

  create(pipelineId, data) {
    return axios.post(`${this.url}/${pipelineId}/lead_scoring_rules`, {
      lead_scoring_rule: data,
    });
  }

  update(pipelineId, id, data) {
    return axios.patch(
      `${this.url}/${pipelineId}/lead_scoring_rules/${id}`,
      { lead_scoring_rule: data }
    );
  }

  delete(pipelineId, id) {
    return axios.delete(
      `${this.url}/${pipelineId}/lead_scoring_rules/${id}`
    );
  }
}

export default new LeadScoringRulesAPI();
