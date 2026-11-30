/* global axios */
import ApiClient from './ApiClient';

class SchedulesAPI extends ApiClient {
  constructor() {
    super('schedules', { accountScoped: true });
  }

  get(params = {}) {
    return axios.get(this.url, { params });
  }
}

export default new SchedulesAPI();
