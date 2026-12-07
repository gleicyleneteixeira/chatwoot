/* global axios */
import ApiClient from './ApiClient';

class PipelinesAPI extends ApiClient {
  constructor() {
    super('pipelines', { accountScoped: true });
  }

  createRecapture() {
    return axios.post(`${this.url}/create_recapture`);
  }
}

export default new PipelinesAPI();
