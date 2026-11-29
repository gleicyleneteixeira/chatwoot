/* global axios */
import ApiClient from './ApiClient';

class DealsAPI extends ApiClient {
  constructor() {
    super('deals', { accountScoped: true });
  }

  getByPipeline(pipelineId) {
    return axios.get(`${this.url}?pipeline_id=${pipelineId}`);
  }

  markAsWon(id) {
    return axios.post(`${this.url}/${id}/mark_as_won`);
  }

  markAsLost(id, lostReason = '') {
    return axios.post(`${this.url}/${id}/mark_as_lost`, {
      lost_reason: lostReason,
    });
  }
}

export default new DealsAPI();
