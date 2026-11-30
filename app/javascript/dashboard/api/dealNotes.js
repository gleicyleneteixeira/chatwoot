/* global axios */
import ApiClient from './ApiClient';

class DealNotesAPI extends ApiClient {
  constructor() {
    super('deals', { accountScoped: true });
  }

  get(dealId) {
    return axios.get(`${this.url}/${dealId}/notes`);
  }

  create(dealId, data) {
    return axios.post(`${this.url}/${dealId}/notes`, { deal_note: data });
  }

  update(dealId, id, data) {
    return axios.patch(`${this.url}/${dealId}/notes/${id}`, {
      deal_note: data,
    });
  }

  delete(dealId, id) {
    return axios.delete(`${this.url}/${dealId}/notes/${id}`);
  }
}

export default new DealNotesAPI();
