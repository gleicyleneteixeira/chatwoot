/* global axios */
import ApiClient from './ApiClient';

class StagesAPI extends ApiClient {
  constructor() {
    super('stages', { accountScoped: true });
  }

  bulkMessage(id, message) {
    return axios.post(`${this.url}/${id}/bulk_message`, { message });
  }
}

export default new StagesAPI();
