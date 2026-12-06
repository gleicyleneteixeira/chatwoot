/* global axios */
import ApiClient from './ApiClient';

class AiHubAPI extends ApiClient {
  constructor() {
    super('ai_hub_credentials', { accountScoped: true });
  }

  create(payload) {
    return axios.post(this.url, { ai_hub_credential: payload });
  }

  update(id, payload) {
    return axios.patch(`${this.url}/${id}`, { ai_hub_credential: payload });
  }

  testConnection(id) {
    return axios.post(`${this.url}/${id}/test_connection`);
  }

  discoverModels(id) {
    return axios.post(`${this.url}/${id}/discover_models`);
  }

  getModels(credentialId) {
    return axios.get(`${this.url}/${credentialId}/ai_hub_models`);
  }

  updateModel(credentialId, id, payload) {
    return axios.patch(`${this.url}/${credentialId}/ai_hub_models/${id}`, {
      ai_hub_model: payload,
    });
  }
}

export default new AiHubAPI();
