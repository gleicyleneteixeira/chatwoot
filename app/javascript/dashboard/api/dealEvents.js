/* global axios */
import ApiClient from './ApiClient';

class DealEventsAPI extends ApiClient {
  constructor() {
    super('deals', { accountScoped: true });
  }

  get(dealId, params = {}) {
    return axios.get(`${this.url}/${dealId}/events`, { params });
  }

  create(dealId, data) {
    return axios.post(`${this.url}/${dealId}/events`, { event: data });
  }

  update(dealId, id, data) {
    return axios.patch(`${this.url}/${dealId}/events/${id}`, {
      event: data,
    });
  }

  delete(dealId, id) {
    return axios.delete(`${this.url}/${dealId}/events/${id}`);
  }
}

export default new DealEventsAPI();
