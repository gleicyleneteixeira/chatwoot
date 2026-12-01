/* global axios */
import ApiClient from './ApiClient';

class DealCustomFieldDefinitionsAPI extends ApiClient {
  constructor() {
    super('deal_custom_field_definitions', { accountScoped: true });
  }

  getByPipeline(pipelineId) {
    return axios.get(`${this.url}?pipeline_id=${pipelineId}`);
  }
}

export default new DealCustomFieldDefinitionsAPI();
