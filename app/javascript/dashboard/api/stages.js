import ApiClient from './ApiClient';

class StagesAPI extends ApiClient {
  constructor() {
    super('stages', { accountScoped: true });
  }
}

export default new StagesAPI();
